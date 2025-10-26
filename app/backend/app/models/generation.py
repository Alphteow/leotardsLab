"""
Generation model
"""
from sqlalchemy import Column, String, Integer, DateTime, ForeignKey, Enum
from sqlalchemy.dialects.postgresql import UUID
from datetime import datetime
import uuid
import enum

from app.db import Base


class GenerationStatus(str, enum.Enum):
    """Generation status enumeration"""
    PENDING = "pending"
    COMPLETED = "completed"
    FAILED = "failed"


class Generation(Base):
    """Generation model"""
    __tablename__ = "generations"
    
    id = Column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)
    user_id = Column(UUID(as_uuid=True), ForeignKey("users.id"), nullable=False, index=True)
    design_id = Column(UUID(as_uuid=True), ForeignKey("designs.id"), nullable=True, index=True)
    provider = Column(String(100), nullable=False, default="bfl")
    prompt = Column(String(1000), nullable=False)
    status = Column(Enum(GenerationStatus), default=GenerationStatus.PENDING, nullable=False)
    cost_cents = Column(Integer, default=0, nullable=False)
    created_at = Column(DateTime, default=datetime.utcnow, nullable=False)
    
    def __repr__(self):
        return f"<Generation {self.id}>"
