-- CreateTable
CREATE TABLE "safe_cod_spot_audits" (
    "id" UUID NOT NULL,
    "spot_id" UUID NOT NULL,
    "actor_id" UUID NOT NULL,
    "action" VARCHAR(20) NOT NULL,
    "changes" JSONB NOT NULL DEFAULT '{}',
    "created_at" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "safe_cod_spot_audits_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE INDEX "safe_cod_spot_audits_spot_id_created_at_idx" ON "safe_cod_spot_audits"("spot_id", "created_at");

-- AddForeignKey
ALTER TABLE "safe_cod_spot_audits" ADD CONSTRAINT "safe_cod_spot_audits_spot_id_fkey" FOREIGN KEY ("spot_id") REFERENCES "safe_cod_spots"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "safe_cod_spot_audits" ADD CONSTRAINT "safe_cod_spot_audits_actor_id_fkey" FOREIGN KEY ("actor_id") REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE;
