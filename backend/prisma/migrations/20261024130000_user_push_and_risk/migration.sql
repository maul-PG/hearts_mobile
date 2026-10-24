-- AlterTable
ALTER TABLE "users" ADD COLUMN "buyer_risk_flag" BOOLEAN NOT NULL DEFAULT false,
ADD COLUMN "device_token" VARCHAR(255);

-- CreateIndex
CREATE UNIQUE INDEX "users_device_token_key" ON "users"("device_token");
