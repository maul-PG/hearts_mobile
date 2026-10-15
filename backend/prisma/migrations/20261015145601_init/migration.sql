-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL,
    "full_name" VARCHAR(120) NOT NULL,
    "username" VARCHAR(60) NOT NULL,
    "email" VARCHAR(120) NOT NULL,
    "password_hash" TEXT NOT NULL,
    "avatar_url" TEXT,
    "wallet_balance" DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    "biometric_enabled" BOOLEAN NOT NULL DEFAULT false,
    "latitude" DOUBLE PRECISION,
    "longitude" DOUBLE PRECISION,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_sessions" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "token_hash" VARCHAR(64) NOT NULL,
    "device_name" VARCHAR(100),
    "ip_address" VARCHAR(45),
    "is_revoked" BOOLEAN NOT NULL DEFAULT false,
    "expires_at" TIMESTAMP(3) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "user_sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "wallet_transactions" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "order_id" UUID,
    "type" VARCHAR(30) NOT NULL,
    "amount_idr" DECIMAL(15,2) NOT NULL,
    "balance_after" DECIMAL(15,2) NOT NULL,
    "description" VARCHAR(255) NOT NULL,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "wallet_transactions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "products" (
    "id" UUID NOT NULL,
    "seller_id" UUID NOT NULL,
    "title" VARCHAR(150) NOT NULL,
    "description" TEXT NOT NULL,
    "category" VARCHAR(50) NOT NULL,
    "size" VARCHAR(20) NOT NULL,
    "condition_rating" VARCHAR(30) NOT NULL,
    "price_idr" DECIMAL(15,2) NOT NULL,
    "image_url" TEXT NOT NULL,
    "style_tags" TEXT[],
    "is_timed_drop" BOOLEAN NOT NULL DEFAULT false,
    "drop_time_utc" TIMESTAMP(3),
    "latitude" DOUBLE PRECISION,
    "longitude" DOUBLE PRECISION,
    "status" VARCHAR(20) NOT NULL DEFAULT 'AVAILABLE',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "products_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "orders" (
    "id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "buyer_id" UUID NOT NULL,
    "seller_id" UUID NOT NULL,
    "game_reward_id" UUID,
    "amount_idr" DECIMAL(15,2) NOT NULL,
    "discount_idr" DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    "net_paid_idr" DECIMAL(15,2) NOT NULL,
    "currency_used" VARCHAR(10) NOT NULL DEFAULT 'IDR',
    "status" VARCHAR(30) NOT NULL DEFAULT 'PAID_IN_ESCROW',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completed_at" TIMESTAMP(3),

    CONSTRAINT "orders_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "blockchain_ledgers" (
    "id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "block_index" INTEGER NOT NULL,
    "timestamp" TIMESTAMP(3) NOT NULL,
    "seller_id" UUID NOT NULL,
    "buyer_id" UUID,
    "price_idr" DECIMAL(15,2) NOT NULL,
    "condition_snapshot" VARCHAR(30) NOT NULL,
    "previous_hash" VARCHAR(64) NOT NULL,
    "current_hash" VARCHAR(64) NOT NULL,

    CONSTRAINT "blockchain_ledgers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "game_sessions" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "started_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "expires_at" TIMESTAMP(3) NOT NULL,
    "is_used" BOOLEAN NOT NULL DEFAULT false,

    CONSTRAINT "game_sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "game_rewards" (
    "id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "score" INTEGER NOT NULL,
    "voucher_code" VARCHAR(40) NOT NULL,
    "discount_amount" DECIMAL(15,2) NOT NULL,
    "is_claimed" BOOLEAN NOT NULL DEFAULT false,
    "claimed_day_wib" VARCHAR(10) NOT NULL,
    "played_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "game_rewards_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "pam_feedbacks" (
    "id" UUID NOT NULL,
    "client_id" UUID NOT NULL,
    "user_id" UUID NOT NULL,
    "student_name" VARCHAR(120) NOT NULL,
    "student_nim" VARCHAR(30) NOT NULL,
    "impression_text" TEXT NOT NULL,
    "suggestion_text" TEXT NOT NULL,
    "rating" INTEGER NOT NULL,
    "updated_at" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "pam_feedbacks_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_username_key" ON "users"("username");

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE UNIQUE INDEX "user_sessions_token_hash_key" ON "user_sessions"("token_hash");

-- CreateIndex
CREATE INDEX "user_sessions_user_id_is_revoked_idx" ON "user_sessions"("user_id", "is_revoked");

-- CreateIndex
CREATE INDEX "wallet_transactions_user_id_created_at_idx" ON "wallet_transactions"("user_id", "created_at");

-- CreateIndex
CREATE INDEX "products_status_category_idx" ON "products"("status", "category");

-- CreateIndex
CREATE INDEX "products_seller_id_idx" ON "products"("seller_id");

-- CreateIndex
CREATE INDEX "orders_buyer_id_status_idx" ON "orders"("buyer_id", "status");

-- CreateIndex
CREATE INDEX "orders_seller_id_status_idx" ON "orders"("seller_id", "status");

-- CreateIndex
CREATE INDEX "orders_product_id_idx" ON "orders"("product_id");

-- CreateIndex
CREATE UNIQUE INDEX "blockchain_ledgers_current_hash_key" ON "blockchain_ledgers"("current_hash");

-- CreateIndex
CREATE INDEX "blockchain_ledgers_product_id_idx" ON "blockchain_ledgers"("product_id");

-- CreateIndex
CREATE UNIQUE INDEX "blockchain_ledgers_product_id_block_index_key" ON "blockchain_ledgers"("product_id", "block_index");

-- CreateIndex
CREATE INDEX "game_sessions_user_id_is_used_idx" ON "game_sessions"("user_id", "is_used");

-- CreateIndex
CREATE UNIQUE INDEX "game_rewards_voucher_code_key" ON "game_rewards"("voucher_code");

-- CreateIndex
CREATE INDEX "game_rewards_user_id_claimed_day_wib_idx" ON "game_rewards"("user_id", "claimed_day_wib");

-- CreateIndex
CREATE UNIQUE INDEX "pam_feedbacks_client_id_key" ON "pam_feedbacks"("client_id");

-- CreateIndex
CREATE INDEX "pam_feedbacks_user_id_idx" ON "pam_feedbacks"("user_id");

-- AddForeignKey
ALTER TABLE "user_sessions" ADD CONSTRAINT "user_sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "wallet_transactions" ADD CONSTRAINT "wallet_transactions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "products" ADD CONSTRAINT "products_seller_id_fkey" FOREIGN KEY ("seller_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_buyer_id_fkey" FOREIGN KEY ("buyer_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_seller_id_fkey" FOREIGN KEY ("seller_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "orders" ADD CONSTRAINT "orders_game_reward_id_fkey" FOREIGN KEY ("game_reward_id") REFERENCES "game_rewards"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "blockchain_ledgers" ADD CONSTRAINT "blockchain_ledgers_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "game_sessions" ADD CONSTRAINT "game_sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "game_rewards" ADD CONSTRAINT "game_rewards_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "pam_feedbacks" ADD CONSTRAINT "pam_feedbacks_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
