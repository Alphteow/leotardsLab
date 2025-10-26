"""
Image generation router
"""
from fastapi import APIRouter

router = APIRouter()


@router.post("/generate")
async def generate_image():
    """Generate image using BFL FLUX"""
    # TODO: Implement BFL FLUX integration
    return {"message": "Not implemented", "image_url": "https://via.placeholder.com/512"}
