"""
Designs router
"""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_designs():
    """List user designs"""
    # TODO: Implement
    return {"designs": []}


@router.post("")
async def create_design():
    """Create new design"""
    # TODO: Implement
    return {"message": "Not implemented"}


@router.get("/{design_id}")
async def get_design(design_id: str):
    """Get design by ID"""
    # TODO: Implement
    return {"message": "Not implemented"}
