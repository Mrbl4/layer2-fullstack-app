INSERT INTO suppliers (id, name, contact_email, phone)
VALUES ('5e1f0001-0000-0000-0000-000000000001', 'TechVision Electronics', 'sales@techvision.com', '+40-21-555-0101'),
       ('5e1f0002-0000-0000-0000-000000000002', 'GreenLeaf Supplies', 'orders@greenleaf.com', '+40-21-555-0202'),
       ('5e1f0003-0000-0000-0000-000000000003', 'ActiveGear Sports', 'wholesale@activegear.com', '+40-21-555-0303');

UPDATE products SET supplier_id = '5e1f0001-0000-0000-0000-000000000001' WHERE id IN (
    'fade0001-0000-0000-0000-000000000001',
    'fade0002-0000-0000-0000-000000000002',
    'fade0003-0000-0000-0000-000000000003'
);

UPDATE products SET supplier_id = '5e1f0002-0000-0000-0000-000000000002' WHERE id IN (
    'fade0004-0000-0000-0000-000000000004',
    'fade0005-0000-0000-0000-000000000005',
    'fade0006-0000-0000-0000-000000000006',
    'fade0007-0000-0000-0000-000000000007'
);

UPDATE products SET supplier_id = '5e1f0003-0000-0000-0000-000000000003' WHERE id IN (
    'fade0008-0000-0000-0000-000000000008',
    'fade0009-0000-0000-0000-000000000009',
    'fade000a-0000-0000-0000-00000000000a'
);

ALTER TABLE products ALTER COLUMN supplier_id SET NOT NULL;
ALTER TABLE products ADD CONSTRAINT fk_products_supplier FOREIGN KEY (supplier_id) REFERENCES suppliers(id);
