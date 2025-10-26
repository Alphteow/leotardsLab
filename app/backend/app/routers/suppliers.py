"""
Suppliers router
"""
from fastapi import APIRouter

router = APIRouter()


@router.get("")
async def list_suppliers():
    """List all suppliers"""
    # TODO: Implement
    return {"suppliers": []}


@router.get("/{slug}")
async def get_supplier(slug: str):
    """Get supplier by slug"""
    # TODO: Implement
    return {"message": "Not implemented"}
