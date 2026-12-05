DO $$
BEGIN
    -- Primary Keys: 13 Dimensions
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_date') THEN
        ALTER TABLE core_dwh.dim_date ADD CONSTRAINT pk_dim_date PRIMARY KEY (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_partner') THEN
        ALTER TABLE core_dwh.dim_partner ADD CONSTRAINT pk_dim_partner PRIMARY KEY (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_reporter') THEN
        ALTER TABLE core_dwh.dim_reporter ADD CONSTRAINT pk_dim_reporter PRIMARY KEY (reporter_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_commodity') THEN
        ALTER TABLE core_dwh.dim_commodity ADD CONSTRAINT pk_dim_commodity PRIMARY KEY (commodity_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_flow') THEN
        ALTER TABLE core_dwh.dim_flow ADD CONSTRAINT pk_dim_flow PRIMARY KEY (flow_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_perspective') THEN
        ALTER TABLE core_dwh.dim_perspective ADD CONSTRAINT pk_dim_perspective PRIMARY KEY (perspective_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_tariff_type') THEN
        ALTER TABLE core_dwh.dim_tariff_type ADD CONSTRAINT pk_dim_tariff_type PRIMARY KEY (tariff_type_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_indicator') THEN
        ALTER TABLE core_dwh.dim_indicator ADD CONSTRAINT pk_dim_indicator PRIMARY KEY (indicator_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_fta') THEN
        ALTER TABLE core_dwh.dim_fta ADD CONSTRAINT pk_dim_fta PRIMARY KEY (fta_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_unit_of_measure') THEN
        ALTER TABLE core_dwh.dim_unit_of_measure ADD CONSTRAINT pk_dim_unit_of_measure PRIMARY KEY (unit_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_world_commodity') THEN
        ALTER TABLE core_dwh.dim_world_commodity ADD CONSTRAINT pk_dim_world_commodity PRIMARY KEY (world_commodity_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_model') THEN
        ALTER TABLE core_dwh.dim_model ADD CONSTRAINT pk_dim_model PRIMARY KEY (model_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_dim_audit') THEN
        ALTER TABLE core_dwh.dim_audit ADD CONSTRAINT pk_dim_audit PRIMARY KEY (audit_key);
    END IF;

    -- Primary Key & Foreign Keys: 1 Bridge
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_bridge_partner_fta') THEN
        ALTER TABLE core_dwh.bridge_partner_fta ADD CONSTRAINT pk_bridge_partner_fta PRIMARY KEY (partner_key, fta_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_bridge_partner') THEN
        ALTER TABLE core_dwh.bridge_partner_fta ADD CONSTRAINT fk_bridge_partner FOREIGN KEY (partner_key) REFERENCES core_dwh.dim_partner (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_bridge_fta') THEN
        ALTER TABLE core_dwh.bridge_partner_fta ADD CONSTRAINT fk_bridge_fta FOREIGN KEY (fta_key) REFERENCES core_dwh.dim_fta (fta_key);
    END IF;

    -- Primary Keys: 5 Facts
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_fact_trade') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT pk_fact_trade PRIMARY KEY (trade_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_fact_tariff_rate') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT pk_fact_tariff_rate PRIMARY KEY (tariff_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_fact_macro_indicator') THEN
        ALTER TABLE core_dwh.fact_macro_indicator ADD CONSTRAINT pk_fact_macro_indicator PRIMARY KEY (macro_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_fact_commodity_price') THEN
        ALTER TABLE core_dwh.fact_commodity_price ADD CONSTRAINT pk_fact_commodity_price PRIMARY KEY (price_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'pk_fact_partner_segment') THEN
        ALTER TABLE core_dwh.fact_partner_segment ADD CONSTRAINT pk_fact_partner_segment PRIMARY KEY (segment_key);
    END IF;

    -- Foreign Keys: fact_trade
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_date') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_date FOREIGN KEY (date_key) REFERENCES core_dwh.dim_date (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_partner') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_partner FOREIGN KEY (partner_key) REFERENCES core_dwh.dim_partner (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_reporter') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_reporter FOREIGN KEY (reporter_key) REFERENCES core_dwh.dim_reporter (reporter_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_commodity') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_commodity FOREIGN KEY (commodity_key) REFERENCES core_dwh.dim_commodity (commodity_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_flow') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_flow FOREIGN KEY (flow_key) REFERENCES core_dwh.dim_flow (flow_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_perspective') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_perspective FOREIGN KEY (perspective_key) REFERENCES core_dwh.dim_perspective (perspective_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_unit') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_unit FOREIGN KEY (qty_unit_key) REFERENCES core_dwh.dim_unit_of_measure (unit_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_trade_audit') THEN
        ALTER TABLE core_dwh.fact_trade ADD CONSTRAINT fk_fact_trade_audit FOREIGN KEY (audit_key) REFERENCES core_dwh.dim_audit (audit_key);
    END IF;

    -- Foreign Keys: fact_tariff_rate
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_tariff_date') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT fk_fact_tariff_date FOREIGN KEY (date_key) REFERENCES core_dwh.dim_date (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_tariff_partner') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT fk_fact_tariff_partner FOREIGN KEY (partner_key) REFERENCES core_dwh.dim_partner (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_tariff_commodity') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT fk_fact_tariff_commodity FOREIGN KEY (commodity_key) REFERENCES core_dwh.dim_commodity (commodity_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_tariff_type') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT fk_fact_tariff_type FOREIGN KEY (tariff_type_key) REFERENCES core_dwh.dim_tariff_type (tariff_type_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_tariff_audit') THEN
        ALTER TABLE core_dwh.fact_tariff_rate ADD CONSTRAINT fk_fact_tariff_audit FOREIGN KEY (audit_key) REFERENCES core_dwh.dim_audit (audit_key);
    END IF;

    -- Foreign Keys: fact_macro_indicator
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_macro_date') THEN
        ALTER TABLE core_dwh.fact_macro_indicator ADD CONSTRAINT fk_fact_macro_date FOREIGN KEY (date_key) REFERENCES core_dwh.dim_date (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_macro_partner') THEN
        ALTER TABLE core_dwh.fact_macro_indicator ADD CONSTRAINT fk_fact_macro_partner FOREIGN KEY (partner_key) REFERENCES core_dwh.dim_partner (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_macro_indicator') THEN
        ALTER TABLE core_dwh.fact_macro_indicator ADD CONSTRAINT fk_fact_macro_indicator FOREIGN KEY (indicator_key) REFERENCES core_dwh.dim_indicator (indicator_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_macro_audit') THEN
        ALTER TABLE core_dwh.fact_macro_indicator ADD CONSTRAINT fk_fact_macro_audit FOREIGN KEY (audit_key) REFERENCES core_dwh.dim_audit (audit_key);
    END IF;

    -- Foreign Keys: fact_commodity_price
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_price_date') THEN
        ALTER TABLE core_dwh.fact_commodity_price ADD CONSTRAINT fk_fact_price_date FOREIGN KEY (date_key) REFERENCES core_dwh.dim_date (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_price_wcomm') THEN
        ALTER TABLE core_dwh.fact_commodity_price ADD CONSTRAINT fk_fact_price_wcomm FOREIGN KEY (world_commodity_key) REFERENCES core_dwh.dim_world_commodity (world_commodity_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_price_unit') THEN
        ALTER TABLE core_dwh.fact_commodity_price ADD CONSTRAINT fk_fact_price_unit FOREIGN KEY (unit_key) REFERENCES core_dwh.dim_unit_of_measure (unit_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_price_audit') THEN
        ALTER TABLE core_dwh.fact_commodity_price ADD CONSTRAINT fk_fact_price_audit FOREIGN KEY (audit_key) REFERENCES core_dwh.dim_audit (audit_key);
    END IF;

    -- Foreign Keys: fact_partner_segment
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_seg_date') THEN
        ALTER TABLE core_dwh.fact_partner_segment ADD CONSTRAINT fk_fact_seg_date FOREIGN KEY (date_key) REFERENCES core_dwh.dim_date (date_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_seg_partner') THEN
        ALTER TABLE core_dwh.fact_partner_segment ADD CONSTRAINT fk_fact_seg_partner FOREIGN KEY (partner_key) REFERENCES core_dwh.dim_partner (partner_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_seg_model') THEN
        ALTER TABLE core_dwh.fact_partner_segment ADD CONSTRAINT fk_fact_seg_model FOREIGN KEY (model_key) REFERENCES core_dwh.dim_model (model_key);
    END IF;
    IF NOT EXISTS (SELECT 1 FROM pg_constraint WHERE conname = 'fk_fact_seg_audit') THEN
        ALTER TABLE core_dwh.fact_partner_segment ADD CONSTRAINT fk_fact_seg_audit FOREIGN KEY (audit_key) REFERENCES core_dwh.dim_audit (audit_key);
    END IF;
END $$;
