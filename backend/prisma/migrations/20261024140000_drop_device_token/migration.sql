-- DropIndex
DROP INDEX IF EXISTS "users_device_token_key";

-- AlterTable
ALTER TABLE "users" DROP COLUMN IF EXISTS "device_token";
