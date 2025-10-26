"""
Supplier model
"""
from sqlalchemy import Column, String, Boolean, DateTime, ARRAY
from sqlalchemy.dialects.postgresql import UUID
from datetime import datetime
import uuid

from app.db import Base


class Supplier(Base):
    """Supplier model"""
    __tablename__ = "suppliers"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    name = Column(String(255), nullable=False)
    slug = Column(String(255), unique=True, nullable=False, index=True)
    logo_url = Column(String(512), nullable=True)
    regions = Column(ARRAY(String), nullable=True)
    specializations = Column(ARRAY(String), nullable=True)
    website = Column(String(512), nullable=True)
    contact_email = Column(String(255), nullable=False)
    is_featured = Column(Boolean, default=False, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    
    def __repr__(self):
        return f"<Supplier {self.name}>"
