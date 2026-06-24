// LiveView JS hooks for Stripe Identity and Stripe Card setup.
//
// The publishable key is embedded in a data attribute on the hook element:
//   data-pk="pk_test_..."
//
// Both hooks communicate with LiveView via push_event / handleEvent:
//   Server → Client:  push_event(socket, "event_name", %{...})
//   Client → Server:  this.pushEvent("event_name", {...})

// Load Stripe.js — injects the CDN script dynamically if not already present.
// This handles both initial page load (script in <head>) and client-side
// LiveView navigation where <head> is not re-rendered.
function waitForStripe(timeout = 8000) {
  return new Promise((resolve, reject) => {
    if (window.Stripe) return resolve(window.Stripe)

    const STRIPE_SRC = "https://js.stripe.com/v3/"
    const existing = document.querySelector(`script[src="${STRIPE_SRC}"]`)

    if (!existing) {
      const script = document.createElement("script")
      script.src = STRIPE_SRC
      script.onload = () => window.Stripe
        ? resolve(window.Stripe)
        : reject(new Error("Stripe not available after script load"))
      script.onerror = () => reject(new Error("Stripe.js failed to load"))
      document.head.appendChild(script)
      return
    }

    // Script tag exists but Stripe hasn't initialised yet — poll
    const start = Date.now()
    const interval = setInterval(() => {
      if (window.Stripe) {
        clearInterval(interval)
        resolve(window.Stripe)
      } else if (Date.now() - start > timeout) {
        clearInterval(interval)
        reject(new Error("Stripe.js failed to load"))
      }
    }, 50)
  })
}

// ── StripeIdentity ─────────────────────────────────────────────────────────
export const StripeIdentity = {
  async mounted() {
    const pk = this.el.dataset.pk
    if (!pk) return

    try {
      const Stripe = await waitForStripe()
      this._stripe = Stripe(pk)
    } catch (e) {
      console.error("[StripeIdentity] Stripe.js not available:", e.message)
      return
    }

    this.handleEvent("start_stripe_identity", async ({ client_secret }) => {
      try {
        const { error } = await this._stripe.verifyIdentity(client_secret)
        if (error) {
          const cancelled =
            error.code === "consent_declined" ||
            (error.message || "").toLowerCase().includes("cancel") ||
            (error.message || "").toLowerCase().includes("closed")
          this.pushEvent("identity_result", { status: cancelled ? "cancelled" : "failed", message: error.message || "" })
        } else {
          this.pushEvent("identity_result", { status: "submitted" })
        }
      } catch (e) {
        this.pushEvent("identity_result", { status: "failed", message: e.message || "Unknown error" })
      }
    })
  }
}

// ── StripeCard ─────────────────────────────────────────────────────────────
// Attach to the card form container element.
// LiveView pushes "mount_card_element" with {client_secret} when step 4 loads.
// LiveView pushes "confirm_card_setup" with {billing_name} on form submit.
// Hook pushes "card_result" with {status, payment_method_id?, message?} back.
export const StripeCard = {
  mounted() {
    const pk = this.el.dataset.pk
    if (!pk) return

    this._stripe = null
    this._cardElement = null
    this._clientSecret = null
    this._pendingMount = null  // queued client_secret if Stripe not ready yet

    // Register handleEvent SYNCHRONOUSLY before any async work so LiveView
    // events delivered during Stripe.js initialisation are not dropped.
    this.handleEvent("mount_card_element", ({ client_secret }) => {
      if (!this._stripe) {
        // Stripe.js still loading — queue the secret and mount once ready.
        this._pendingMount = client_secret
        return
      }
      this._mountCard(client_secret)
    })

    this.handleEvent("confirm_card_setup", async ({ billing_name }) => {
      if (!this._stripe || !this._cardElement || !this._clientSecret) {
        this.pushEvent("card_result", { status: "error", message: "Card form not ready. Please refresh and try again." })
        return
      }
      await this._confirmSetup(billing_name)
    })

    // Initialise Stripe asynchronously; process any queued mount on ready.
    waitForStripe()
      .then(Stripe => {
        this._stripe = Stripe(pk)
        if (this._pendingMount) {
          this._mountCard(this._pendingMount)
          this._pendingMount = null
        }
      })
      .catch(e => {
        console.error("[StripeCard] Stripe.js not available:", e.message)
      })
  },

  _mountCard(client_secret) {
    this._clientSecret = client_secret

    if (this._cardElement) {
      this._cardElement.destroy()
      this._cardElement = null
    }

    const container = document.getElementById("stripe-card-element")
    if (!container) return

    const elements = this._stripe.elements()
    this._cardElement = elements.create("card", {
      hidePostalCode: false,
      style: {
        base: {
          fontSize: "16px",
          color: "#374151",
          fontFamily: "ui-sans-serif, system-ui, sans-serif",
          "::placeholder": { color: "#9CA3AF" }
        },
        invalid: { color: "#EF4444" }
      }
    })
    this._cardElement.mount(container)
  },

  async _confirmSetup(billing_name) {
    try {
      const { setupIntent, error } = await this._stripe.confirmCardSetup(
        this._clientSecret,
        { payment_method: { card: this._cardElement, billing_details: { name: billing_name } } }
      )

      if (error) {
        this.pushEvent("card_result", { status: "error", message: error.message || "Card setup failed" })
      } else {
        this.pushEvent("card_result", {
          status: "success",
          payment_method_id: setupIntent.payment_method
        })
      }
    } catch (e) {
      this.pushEvent("card_result", { status: "error", message: e.message || "Unexpected error" })
    }
  },

  destroyed() {
    if (this._cardElement) {
      this._cardElement.destroy()
      this._cardElement = null
    }
  }
}
