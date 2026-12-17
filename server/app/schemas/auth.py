from __future__ import annotations

from typing import Any, Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field


class Message(BaseModel):
    message: str


class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: EmailStr
    password: str = Field(min_length=8, max_length=128)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str


class GoogleLoginRequest(BaseModel):
    id_token: str = Field(min_length=16)


class GoogleSignupCompleteRequest(BaseModel):
    signup_token: str = Field(min_length=16)
    name: str = Field(min_length=2, max_length=80)
    password: str = Field(min_length=8, max_length=128)


class GoogleSignupRequired(BaseModel):
    status: Literal["signup_required"] = "signup_required"
    signup_token: str
    email: EmailStr
    name: str
    picture: str | None = None


class RefreshRequest(BaseModel):
    refresh_token: str


class TokenPair(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class UserOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: str
    email: str
    name: str
    locale: str
    points_balance: int
    streak_days: int
    avatar_url: str | None = None
    created_at: Any | None = None


class AuthResponse(BaseModel):
    status: Literal["authenticated"] = "authenticated"
    access_token: str
    refresh_token: str
    token_type: str = "bearer"
    user: UserOut


class UpdateUserRequest(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=80)
    locale: str | None = Field(default=None, pattern="^(id|en)$")
