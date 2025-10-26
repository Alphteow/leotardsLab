"""
Billing router (Stripe)
"""
from fastapi import APIRouter

router = APIRouter()


@router.post("/checkout")
async def create_checkout():
    """Create Stripe checkout session"""
    # TODO: Implement Stripe Checkout
    return {"message": "Not implemented"}


@router.post("/webhook")
async def stripe_webhook():
    """Handle Stripe webhooks"""
    # TODO: Implement webhook handler
    return {"message": "Not implemented"}
