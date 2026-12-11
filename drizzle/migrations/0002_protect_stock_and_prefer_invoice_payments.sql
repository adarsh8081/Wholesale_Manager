REVOKE UPDATE ON public.products FROM authenticated;
GRANT UPDATE(name,brand,category,unit,pack_size_milli,hsn,gst_rate_bp,purchase_price_paise,selling_price_paise,mrp_paise,reorder_level_milli,is_active) ON public.products TO authenticated;
CREATE OR REPLACE FUNCTION public.reallocate_payments(cid uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p record; b record; remaining bigint; alloc bigint;
BEGIN
IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM customers WHERE id=cid AND owner_id=auth.uid()) THEN RAISE EXCEPTION 'Customer not found'; END IF;
PERFORM pg_advisory_xact_lock(hashtextextended(auth.uid()::text,0));
UPDATE payment_allocations SET is_void=true WHERE owner_id=auth.uid() AND payment_id IN(SELECT id FROM payments WHERE customer_id=cid AND owner_id=auth.uid());
UPDATE bills SET paid_paise=0,status=CASE WHEN total_paise=0 THEN 'PAID' ELSE 'UNPAID' END WHERE customer_id=cid AND owner_id=auth.uid() AND status<>'CANCELLED';
FOR p IN SELECT * FROM payments WHERE customer_id=cid AND owner_id=auth.uid() AND NOT is_void ORDER BY paid_on,created_at,id LOOP
remaining:=p.amount_paise;
FOR b IN SELECT * FROM bills WHERE customer_id=cid AND owner_id=auth.uid() AND status<>'CANCELLED' AND paid_paise<total_paise ORDER BY CASE WHEN bill_no=p.reference THEN 0 ELSE 1 END,bill_date,created_at,id LOOP
EXIT WHEN remaining<=0; alloc:=least(remaining,b.total_paise-b.paid_paise);
INSERT INTO payment_allocations(owner_id,payment_id,bill_id,amount_paise) VALUES(auth.uid(),p.id,b.id,alloc);
UPDATE bills SET paid_paise=paid_paise+alloc,status=CASE WHEN paid_paise+alloc>=total_paise THEN 'PAID' ELSE 'PARTIAL' END WHERE id=b.id;
remaining:=remaining-alloc;
END LOOP; END LOOP; END $$;
REVOKE ALL ON FUNCTION public.reallocate_payments(uuid) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.reallocate_payments(uuid) TO authenticated;