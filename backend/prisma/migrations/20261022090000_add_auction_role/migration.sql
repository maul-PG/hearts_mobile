-- AlterTable
ALTER TABLE "users" ADD COLUMN     "role" VARCHAR(10) NOT NULL DEFAULT 'USER';

-- CreateTable
CREATE TABLE "auctions" (
    "id" UUID NOT NULL,
    "product_id" UUID NOT NULL,
    "requested_by_id" UUID NOT NULL,
    "proposed_start_price" DECIMAL(15,2) NOT NULL,
    "starting_price_idr" DECIMAL(15,2),
    "bid_increment_idr" DECIMAL(15,2),
    "starts_at_utc" TIMESTAMP(3),
    "ends_at_utc" TIMESTAMP(3),
    "status" VARCHAR(20) NOT NULL DEFAULT 'PENDING',
    "current_bid_idr" DECIMAL(15,2),
    "current_bidder_id" UUID,
    "winner_id" UUID,
    "winning_bid_idr" DECIMAL(15,2),
    "payment_deadline_utc" TIMESTAMP(3),
    "review_note" VARCHAR(255),
    "finalized_at" TIMESTAMP(3),
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "auctions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "auction_bids" (
    "id" UUID NOT NULL,
    "auction_id" UUID NOT NULL,
    "bidder_id" UUID NOT NULL,
    "amount_idr" DECIMAL(15,2) NOT NULL,
    "is_winning" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "auction_bids_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "auctions_product_id_key" ON "auctions"("product_id");

-- CreateIndex
CREATE INDEX "auctions_status_starts_at_utc_idx" ON "auctions"("status", "starts_at_utc");

-- CreateIndex
CREATE INDEX "auctions_status_ends_at_utc_idx" ON "auctions"("status", "ends_at_utc");

-- CreateIndex
CREATE INDEX "auction_bids_auction_id_amount_idr_idx" ON "auction_bids"("auction_id", "amount_idr");

-- CreateIndex
CREATE INDEX "auction_bids_bidder_id_created_at_idx" ON "auction_bids"("bidder_id", "created_at");

-- AddForeignKey
ALTER TABLE "auctions" ADD CONSTRAINT "auctions_product_id_fkey" FOREIGN KEY ("product_id") REFERENCES "products"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "auctions" ADD CONSTRAINT "auctions_requested_by_id_fkey" FOREIGN KEY ("requested_by_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "auctions" ADD CONSTRAINT "auctions_winner_id_fkey" FOREIGN KEY ("winner_id") REFERENCES "users"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "auction_bids" ADD CONSTRAINT "auction_bids_auction_id_fkey" FOREIGN KEY ("auction_id") REFERENCES "auctions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "auction_bids" ADD CONSTRAINT "auction_bids_bidder_id_fkey" FOREIGN KEY ("bidder_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
