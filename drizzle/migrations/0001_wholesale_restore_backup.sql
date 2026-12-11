CREATE FUNCTION public.restore_wholesale_backup(backup jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE uid uuid:=auth.uid(); t text; row_data jsonb; body jsonb; total integer:=0;
BEGIN
IF uid IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
PERFORM pg_advisory_xact_lock(hashtextextended(uid::text,0));
IF EXISTS(SELECT 1 FROM customers WHERE owner_id=uid) OR EXISTS(SELECT 1 FROM products WHERE owner_id=uid) OR EXISTS(SELECT 1 FROM bills WHERE owner_id=uid) OR EXISTS(SELECT 1 FROM suppliers WHERE owner_id=uid) THEN RAISE EXCEPTION 'Restore requires an empty business workspace. Existing data will not be overwritten.'; END IF;
IF coalesce((backup->>'version')::integer,0)<>1 OR jsonb_typeof(backup->'data')<>'object' THEN RAISE EXCEPTION 'Unsupported backup file'; END IF;
body:=backup->'data';
FOREACH t IN ARRAY ARRAY['customers','suppliers','products','bills','bill_items','payments','payment_allocations','purchases','purchase_items','stock_movements'] LOOP
IF jsonb_typeof(body->t)<>'array' THEN RAISE EXCEPTION 'Missing backup section: %',t; END IF;
FOR row_data IN SELECT * FROM jsonb_array_elements(body->t) LOOP
row_data:=row_data||jsonb_build_object('owner_id',uid);
EXECUTE format('INSERT INTO public.%I SELECT (jsonb_populate_record(NULL::public.%I, $1)).*',t,t) USING row_data;
total:=total+1; IF total>200000 THEN RAISE EXCEPTION 'Backup contains too many rows'; END IF;
END LOOP; END LOOP;
IF EXISTS(SELECT 1 FROM bills b JOIN customers c ON c.id=b.customer_id WHERE b.owner_id=uid AND c.owner_id<>uid) OR EXISTS(SELECT 1 FROM bill_items i JOIN bills b ON b.id=i.bill_id JOIN products p ON p.id=i.product_id WHERE i.owner_id=uid AND (b.owner_id<>uid OR p.owner_id<>uid)) OR EXISTS(SELECT 1 FROM payments p JOIN customers c ON c.id=p.customer_id WHERE p.owner_id=uid AND c.owner_id<>uid) OR EXISTS(SELECT 1 FROM payment_allocations a JOIN payments p ON p.id=a.payment_id JOIN bills b ON b.id=a.bill_id WHERE a.owner_id=uid AND (p.owner_id<>uid OR b.owner_id<>uid)) OR EXISTS(SELECT 1 FROM purchases p JOIN suppliers s ON s.id=p.supplier_id WHERE p.owner_id=uid AND s.owner_id<>uid) OR EXISTS(SELECT 1 FROM purchase_items i JOIN purchases p ON p.id=i.purchase_id JOIN products d ON d.id=i.product_id WHERE i.owner_id=uid AND (p.owner_id<>uid OR d.owner_id<>uid)) OR EXISTS(SELECT 1 FROM stock_movements m JOIN products p ON p.id=m.product_id WHERE m.owner_id=uid AND p.owner_id<>uid) THEN RAISE EXCEPTION 'Invalid backup ownership relations'; END IF;
INSERT INTO app_settings(owner_id,value) VALUES(uid,coalesce(body->'settings','{}')) ON CONFLICT(owner_id) DO UPDATE SET value=excluded.value;
INSERT INTO bill_sequences(owner_id,fy,last_no) SELECT uid,fy,max(substring(bill_no from '([0-9]+)$')::integer) FROM bills WHERE owner_id=uid GROUP BY fy ON CONFLICT(owner_id,fy) DO UPDATE SET last_no=greatest(bill_sequences.last_no,excluded.last_no);
RETURN jsonb_build_object('rows',total);
END $$;
REVOKE ALL ON FUNCTION public.restore_wholesale_backup(jsonb) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.restore_wholesale_backup(jsonb) TO authenticated;