ALTER TABLE customers ADD COLUMN plan TEXT NOT NULL CHECK (plan IN ('free', 'pro'));

CREATE INDEX customers_plan_idx ON customers (plan);
