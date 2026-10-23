CREATE TABLE "safe_cod_spots" (
    "id" UUID NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "address" TEXT NOT NULL,
    "maps_url" TEXT NOT NULL,
    "latitude" DOUBLE PRECISION NOT NULL,
    "longitude" DOUBLE PRECISION NOT NULL,
    "city" VARCHAR(100) NOT NULL,
    "opening_hours" VARCHAR(150),
    "notes" VARCHAR(255),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT "safe_cod_spots_pkey" PRIMARY KEY ("id")
);

ALTER TABLE "orders"
    ADD COLUMN "fulfillment_method" VARCHAR(20) NOT NULL DEFAULT 'DELIVERY',
    ADD COLUMN "cod_spot_id" UUID,
    ADD COLUMN "cod_payment_token" VARCHAR(64),
    ADD COLUMN "cod_qr_displayed_at" TIMESTAMP(3),
    ADD COLUMN "cod_deadline_at" TIMESTAMP(3),
    ADD COLUMN "cod_meetup_at" TIMESTAMP(3),
    ADD COLUMN "cod_meetup_status" VARCHAR(20),
    ADD COLUMN "cod_proof_url" TEXT,
    ADD COLUMN "buyer_no_show" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN "buyer_risk_flag" BOOLEAN NOT NULL DEFAULT false,
    ADD COLUMN "service_fee_idr" DECIMAL(15,2) NOT NULL DEFAULT 0.00,
    ADD COLUMN "tracking_events" JSONB NOT NULL DEFAULT '[]'::jsonb,
    ADD COLUMN "online_deadline_at" TIMESTAMP(3),
    ADD COLUMN "delivered_at" TIMESTAMP(3),
    ADD COLUMN "seller_accepted_at" TIMESTAMP(3);

CREATE UNIQUE INDEX "orders_cod_payment_token_key" ON "orders"("cod_payment_token");
CREATE INDEX "safe_cod_spots_city_is_active_idx" ON "safe_cod_spots"("city", "is_active");
ALTER TABLE "orders" ADD CONSTRAINT "orders_cod_spot_id_fkey"
    FOREIGN KEY ("cod_spot_id") REFERENCES "safe_cod_spots"("id") ON DELETE SET NULL ON UPDATE CASCADE;
