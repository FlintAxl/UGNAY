from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    DB_URI: str
    DATABASE_NAME: str = "Ugnay"

    JWT_SECRET: str
    JWT_ALGORITHM: str = "HS256"
    ACCESS_TOKEN_EXPIRE_MINUTES: int = 30
    REFRESH_TOKEN_EXPIRE_DAYS: int = 7
    FACE_CHALLENGE_EXPIRE_MINUTES: int = 5
    PMES_TOKEN_EXPIRE_DAYS: int = 7

    CLOUDINARY_CLOUD_NAME: str
    CLOUDINARY_API_KEY: str
    CLOUDINARY_API_SECRET: str
    CLOUDINARY_UPLOAD_FOLDER: str = "ugnay"

    FACE_SERVICE_URL: str = "http://localhost:8001"
    FACE_THRESHOLD: float = 0.4
    AI_SERVICE_URL: str = "http://localhost:8002"

    FACEBOOK_PAGE_ID: str = ""
    FACEBOOK_PAGE_ACCESS_TOKEN: str = ""
    FACEBOOK_GRAPH_VERSION: str = "v26.0"
    FACEBOOK_POST_TIMEOUT_SECONDS: float = 10.0

    FIREBASE_SERVICE_ACCOUNT_PATH: str = ""
    FIREBASE_SERVICE_ACCOUNT_JSON: str = ""
    CORS_ORIGINS: str = "*"


settings = Settings()