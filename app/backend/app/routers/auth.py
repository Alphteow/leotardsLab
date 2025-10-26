"""
Authentication router
"""
from fastapi import APIRouter

router = APIRouter()


@router.get("/user")
async def get_current_user():
    """Get current authenticated user"""
    # TODO: Implement Cognito JWT verification
    return {"message": "Not implemented"}
