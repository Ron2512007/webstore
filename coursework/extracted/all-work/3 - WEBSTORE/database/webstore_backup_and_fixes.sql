-- 1) backup: full copy of every webstore table into webstore_backup_20261130
CREATE DATABASE IF NOT EXISTS webstore_backup_20261130;
CREATE TABLE webstore_backup_20261130.store_users     AS SELECT * FROM webstore.store_users;
CREATE TABLE webstore_backup_20261130.categories      AS SELECT * FROM webstore.categories;
CREATE TABLE webstore_backup_20261130.products        AS SELECT * FROM webstore.products;
CREATE TABLE webstore_backup_20261130.shopping_carts  AS SELECT * FROM webstore.shopping_carts;
CREATE TABLE webstore_backup_20261130.cart_items      AS SELECT * FROM webstore.cart_items;
CREATE TABLE webstore_backup_20261130.customer_orders AS SELECT * FROM webstore.customer_orders;
CREATE TABLE webstore_backup_20261130.order_items     AS SELECT * FROM webstore.order_items;

-- 2) fixes
USE webstore;
ALTER TABLE products    ADD CONSTRAINT chk_products_price    CHECK (price >= 0);
ALTER TABLE order_items ADD CONSTRAINT chk_order_items_price CHECK (price_at_purchase >= 0);

CREATE TEMPORARY TABLE dup_totals AS
  SELECT MIN(id) AS keep_id, SUM(quantity) AS total
  FROM cart_items GROUP BY cart_id, product_id HAVING COUNT(*) > 1;
UPDATE cart_items k JOIN dup_totals d ON k.id = d.keep_id SET k.quantity = d.total;
DROP TEMPORARY TABLE dup_totals;
DELETE c FROM cart_items c
JOIN cart_items k ON k.cart_id = c.cart_id AND k.product_id = c.product_id AND k.id < c.id;
ALTER TABLE cart_items ADD CONSTRAINT uq_cart_product UNIQUE (cart_id, product_id);

UPDATE store_users SET role = 'CUSTOMER' WHERE role IS NULL;
ALTER TABLE store_users MODIFY role enum('ADMIN','CUSTOMER') NOT NULL DEFAULT 'CUSTOMER';

-- 3) check
SELECT CONCAT('CHECK ', CONSTRAINT_NAME) AS result FROM information_schema.CHECK_CONSTRAINTS WHERE CONSTRAINT_SCHEMA='webstore'
UNION ALL SELECT CONCAT('UNIQUE ', INDEX_NAME) FROM information_schema.STATISTICS WHERE TABLE_SCHEMA='webstore' AND INDEX_NAME='uq_cart_product' AND SEQ_IN_INDEX=1
UNION ALL SELECT CONCAT('ROLE ', COLUMN_TYPE, ' nullable=', IS_NULLABLE, ' default=', COLUMN_DEFAULT) FROM information_schema.COLUMNS WHERE TABLE_SCHEMA='webstore' AND TABLE_NAME='store_users' AND COLUMN_NAME='role'
UNION ALL SELECT CONCAT('BACKUP rows cart_items=', (SELECT COUNT(*) FROM webstore_backup_20261130.cart_items), ' now=', (SELECT COUNT(*) FROM webstore.cart_items));
