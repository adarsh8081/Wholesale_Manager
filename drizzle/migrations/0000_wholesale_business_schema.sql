CREATE TABLE public.customers (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), name text NOT NULL, shop_name text NOT NULL DEFAULT '', phone text NOT NULL DEFAULT '', address text NOT NULL DEFAULT '', area text NOT NULL DEFAULT '', gstin text NOT NULL DEFAULT '', credit_limit_paise bigint NOT NULL DEFAULT 0, opening_balance_paise bigint NOT NULL DEFAULT 0, notes text NOT NULL DEFAULT '', is_active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT,INSERT,UPDATE,DELETE ON public.customers TO authenticated; GRANT ALL ON public.customers TO service_role;
ALTER TABLE public.customers ENABLE ROW LEVEL SECURITY; CREATE POLICY own_customers ON public.customers TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.suppliers (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), name text NOT NULL, phone text NOT NULL DEFAULT '', address text NOT NULL DEFAULT '', gstin text NOT NULL DEFAULT '', notes text NOT NULL DEFAULT '', opening_payable_paise bigint NOT NULL DEFAULT 0, is_active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT,INSERT,UPDATE,DELETE ON public.suppliers TO authenticated; GRANT ALL ON public.suppliers TO service_role;
ALTER TABLE public.suppliers ENABLE ROW LEVEL SECURITY; CREATE POLICY own_suppliers ON public.suppliers TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.products (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), name text NOT NULL, brand text NOT NULL DEFAULT '', category text NOT NULL DEFAULT '', unit text NOT NULL DEFAULT 'pkt', pack_size_milli bigint NOT NULL DEFAULT 1000, hsn text NOT NULL DEFAULT '', gst_rate_bp integer NOT NULL DEFAULT 0, purchase_price_paise bigint NOT NULL DEFAULT 0 CHECK(purchase_price_paise>=0), selling_price_paise bigint NOT NULL DEFAULT 0 CHECK(selling_price_paise>=0), mrp_paise bigint NOT NULL DEFAULT 0, stock_milli bigint NOT NULL DEFAULT 0, reorder_level_milli bigint NOT NULL DEFAULT 0, is_active boolean NOT NULL DEFAULT true, created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT,INSERT,UPDATE ON public.products TO authenticated; GRANT ALL ON public.products TO service_role;
ALTER TABLE public.products ENABLE ROW LEVEL SECURITY; CREATE POLICY own_products ON public.products TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.bills (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), bill_no text NOT NULL, fy text NOT NULL, customer_id uuid NOT NULL REFERENCES public.customers(id), bill_date date NOT NULL DEFAULT current_date, due_date date, subtotal_paise bigint NOT NULL, discount_paise bigint NOT NULL DEFAULT 0, tax_paise bigint NOT NULL DEFAULT 0, round_off_paise bigint NOT NULL DEFAULT 0, total_paise bigint NOT NULL CHECK(total_paise>=0), paid_paise bigint NOT NULL DEFAULT 0, status text NOT NULL DEFAULT 'UNPAID', notes text NOT NULL DEFAULT '', cancelled_at timestamptz, cancel_reason text, created_at timestamptz NOT NULL DEFAULT now(), UNIQUE(owner_id,bill_no));
GRANT SELECT ON public.bills TO authenticated; GRANT ALL ON public.bills TO service_role;
ALTER TABLE public.bills ENABLE ROW LEVEL SECURITY; CREATE POLICY own_bills ON public.bills TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.bill_items (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), bill_id uuid NOT NULL REFERENCES public.bills(id), product_id uuid NOT NULL REFERENCES public.products(id), product_name text NOT NULL, unit text NOT NULL, qty_milli bigint NOT NULL CHECK(qty_milli>0), rate_paise bigint NOT NULL CHECK(rate_paise>=0), cost_paise bigint NOT NULL, discount_paise bigint NOT NULL DEFAULT 0, tax_bp integer NOT NULL DEFAULT 0, taxable_paise bigint NOT NULL, tax_paise bigint NOT NULL DEFAULT 0, line_total_paise bigint NOT NULL);
GRANT SELECT ON public.bill_items TO authenticated; GRANT ALL ON public.bill_items TO service_role;
ALTER TABLE public.bill_items ENABLE ROW LEVEL SECURITY; CREATE POLICY own_bill_items ON public.bill_items TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.payments (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), customer_id uuid NOT NULL REFERENCES public.customers(id), amount_paise bigint NOT NULL CHECK(amount_paise>0), mode text NOT NULL DEFAULT 'CASH' CHECK(mode IN ('CASH','UPI','CHEQUE','BANK')), paid_on date NOT NULL DEFAULT current_date, reference text NOT NULL DEFAULT '', notes text NOT NULL DEFAULT '', is_void boolean NOT NULL DEFAULT false, void_reason text, created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT ON public.payments TO authenticated; GRANT ALL ON public.payments TO service_role;
ALTER TABLE public.payments ENABLE ROW LEVEL SECURITY; CREATE POLICY own_payments ON public.payments TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.payment_allocations (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), payment_id uuid NOT NULL REFERENCES public.payments(id), bill_id uuid NOT NULL REFERENCES public.bills(id), amount_paise bigint NOT NULL CHECK(amount_paise>0), is_void boolean NOT NULL DEFAULT false);
GRANT SELECT ON public.payment_allocations TO authenticated; GRANT ALL ON public.payment_allocations TO service_role;
ALTER TABLE public.payment_allocations ENABLE ROW LEVEL SECURITY; CREATE POLICY own_allocations ON public.payment_allocations TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.purchases (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), supplier_id uuid REFERENCES public.suppliers(id), invoice_no text NOT NULL DEFAULT '', purchase_date date NOT NULL DEFAULT current_date, total_paise bigint NOT NULL DEFAULT 0, paid_paise bigint NOT NULL DEFAULT 0, status text NOT NULL DEFAULT 'ACTIVE', notes text NOT NULL DEFAULT '', created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT ON public.purchases TO authenticated; GRANT ALL ON public.purchases TO service_role;
ALTER TABLE public.purchases ENABLE ROW LEVEL SECURITY; CREATE POLICY own_purchases ON public.purchases TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.purchase_items (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), purchase_id uuid NOT NULL REFERENCES public.purchases(id), product_id uuid NOT NULL REFERENCES public.products(id), qty_milli bigint NOT NULL, cost_paise bigint NOT NULL, line_total_paise bigint NOT NULL);
GRANT SELECT ON public.purchase_items TO authenticated; GRANT ALL ON public.purchase_items TO service_role;
ALTER TABLE public.purchase_items ENABLE ROW LEVEL SECURITY; CREATE POLICY own_purchase_items ON public.purchase_items TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.stock_movements (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), product_id uuid NOT NULL REFERENCES public.products(id), type text NOT NULL, qty_delta_milli bigint NOT NULL, ref_type text, ref_id uuid, reason text NOT NULL DEFAULT '', created_at timestamptz NOT NULL DEFAULT now());
GRANT SELECT ON public.stock_movements TO authenticated; GRANT ALL ON public.stock_movements TO service_role;
ALTER TABLE public.stock_movements ENABLE ROW LEVEL SECURITY; CREATE POLICY own_stock_movements ON public.stock_movements TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.bill_sequences (owner_id uuid NOT NULL DEFAULT auth.uid(), fy text NOT NULL, last_no integer NOT NULL DEFAULT 0, PRIMARY KEY(owner_id,fy));
GRANT SELECT ON public.bill_sequences TO authenticated; GRANT ALL ON public.bill_sequences TO service_role;
ALTER TABLE public.bill_sequences ENABLE ROW LEVEL SECURITY; CREATE POLICY own_sequences ON public.bill_sequences TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.app_settings (owner_id uuid PRIMARY KEY DEFAULT auth.uid(), value jsonb NOT NULL DEFAULT '{"business_name":"Wholesale Manager","bill_prefix":"INV","gst_enabled":false,"round_off":true,"allow_negative_stock":true,"language":"en"}'::jsonb);
GRANT SELECT,INSERT,UPDATE ON public.app_settings TO authenticated; GRANT ALL ON public.app_settings TO service_role;
ALTER TABLE public.app_settings ENABLE ROW LEVEL SECURITY; CREATE POLICY own_settings ON public.app_settings TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE TABLE public.error_log (id uuid PRIMARY KEY DEFAULT gen_random_uuid(), owner_id uuid NOT NULL DEFAULT auth.uid(), at timestamptz NOT NULL DEFAULT now(), area text, message text, stack text);
GRANT SELECT,INSERT ON public.error_log TO authenticated; GRANT ALL ON public.error_log TO service_role;
ALTER TABLE public.error_log ENABLE ROW LEVEL SECURITY; CREATE POLICY own_errors ON public.error_log TO authenticated USING(owner_id=auth.uid()) WITH CHECK(owner_id=auth.uid());
CREATE INDEX bills_owner_customer ON public.bills(owner_id,customer_id,bill_date); CREATE INDEX products_owner ON public.products(owner_id); CREATE INDEX payments_owner ON public.payments(owner_id,customer_id);
CREATE FUNCTION public.reallocate_payments(cid uuid) RETURNS void LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE p record; b record; remaining bigint; alloc bigint;
BEGIN
IF auth.uid() IS NULL OR NOT EXISTS(SELECT 1 FROM customers WHERE id=cid AND owner_id=auth.uid()) THEN RAISE EXCEPTION 'Customer not found'; END IF;
UPDATE payment_allocations SET is_void=true WHERE owner_id=auth.uid() AND payment_id IN(SELECT id FROM payments WHERE customer_id=cid AND owner_id=auth.uid());
UPDATE bills SET paid_paise=0,status=CASE WHEN total_paise=0 THEN 'PAID' ELSE 'UNPAID' END WHERE customer_id=cid AND owner_id=auth.uid() AND status<>'CANCELLED';
FOR p IN SELECT * FROM payments WHERE customer_id=cid AND owner_id=auth.uid() AND NOT is_void ORDER BY paid_on,created_at,id LOOP
remaining:=p.amount_paise;
FOR b IN SELECT * FROM bills WHERE customer_id=cid AND owner_id=auth.uid() AND status<>'CANCELLED' AND paid_paise<total_paise ORDER BY bill_date,created_at,id LOOP
EXIT WHEN remaining<=0; alloc:=least(remaining,b.total_paise-b.paid_paise);
INSERT INTO payment_allocations(owner_id,payment_id,bill_id,amount_paise) VALUES(auth.uid(),p.id,b.id,alloc);
UPDATE bills SET paid_paise=paid_paise+alloc,status=CASE WHEN paid_paise+alloc>=total_paise THEN 'PAID' ELSE 'PARTIAL' END WHERE id=b.id;
remaining:=remaining-alloc;
END LOOP; END LOOP; END $$;
REVOKE ALL ON FUNCTION public.reallocate_payments(uuid) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.reallocate_payments(uuid) TO authenticated;
CREATE FUNCTION public.wholesale_action(action text, payload jsonb) RETURNS jsonb LANGUAGE plpgsql SECURITY DEFINER SET search_path=public AS $$
DECLARE uid uuid:=auth.uid(); cid uuid; bid uuid; pid uuid; purid uuid; p products%ROWTYPE; b bills%ROWTYPE; line jsonb; q bigint; rate bigint; cost bigint; amount bigint; subtotal bigint:=0; tax bigint:=0; total bigint; discount bigint; initial bigint; seq integer; fiscal text; billnum text; dt date; prefs jsonb; gst boolean; roundup boolean; warnings jsonb:='[]';
BEGIN
IF uid IS NULL THEN RAISE EXCEPTION 'Sign in required'; END IF;
PERFORM pg_advisory_xact_lock(hashtextextended(uid::text,0));
SELECT value INTO prefs FROM app_settings WHERE owner_id=uid; prefs:=coalesce(prefs,'{}');
IF action='bill' THEN
cid:=(payload->>'customer_id')::uuid; IF NOT EXISTS(SELECT 1 FROM customers WHERE id=cid AND owner_id=uid AND is_active) THEN RAISE EXCEPTION 'Choose an active customer'; END IF;
IF jsonb_array_length(payload->'lines')=0 THEN RAISE EXCEPTION 'Add at least one item'; END IF;
dt:=coalesce((payload->>'bill_date')::date,current_date); gst:=coalesce((prefs->>'gst_enabled')::boolean,false); roundup:=coalesce((prefs->>'round_off')::boolean,true);
FOR line IN SELECT * FROM jsonb_array_elements(payload->'lines') LOOP
SELECT * INTO p FROM products WHERE id=(line->>'product_id')::uuid AND owner_id=uid AND is_active FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Product not found'; END IF;
q:=(line->>'qty_milli')::bigint; rate:=(line->>'rate_paise')::bigint; IF q<=0 OR rate<0 THEN RAISE EXCEPTION 'Invalid quantity or rate'; END IF;
amount:=floor((q::numeric*rate+500)/1000); subtotal:=subtotal+amount; IF gst THEN tax:=tax+floor((amount::numeric*p.gst_rate_bp+5000)/10000); END IF;
END LOOP;
discount:=coalesce((payload->>'discount_paise')::bigint,0); IF discount<0 OR discount>subtotal THEN RAISE EXCEPTION 'Discount exceeds subtotal'; END IF;
IF subtotal>0 THEN tax:=floor((tax::numeric*(subtotal-discount)+subtotal/2)/subtotal); END IF; total:=subtotal-discount+tax; IF roundup THEN total:=floor((total+50)::numeric/100)*100; END IF;
initial:=coalesce((payload->>'initial_payment_paise')::bigint,0); IF initial<0 OR initial>total THEN RAISE EXCEPTION 'Payment exceeds bill total'; END IF;
fiscal:=CASE WHEN extract(month FROM dt)>=4 THEN extract(year FROM dt)::int::text||'-'||right((extract(year FROM dt)::int+1)::text,2) ELSE (extract(year FROM dt)::int-1)::text||'-'||right(extract(year FROM dt)::int::text,2) END;
INSERT INTO bill_sequences(owner_id,fy,last_no) VALUES(uid,fiscal,1) ON CONFLICT(owner_id,fy) DO UPDATE SET last_no=bill_sequences.last_no+1 RETURNING last_no INTO seq;
billnum:=coalesce(nullif(prefs->>'bill_prefix',''),'INV')||'-'||fiscal||'-'||lpad(seq::text,4,'0');
INSERT INTO bills(owner_id,bill_no,fy,customer_id,bill_date,due_date,subtotal_paise,discount_paise,tax_paise,round_off_paise,total_paise,notes) VALUES(uid,billnum,fiscal,cid,dt,coalesce((payload->>'due_date')::date,dt+7),subtotal,discount,tax,total-(subtotal-discount+tax),total,coalesce(payload->>'notes','')) RETURNING id INTO bid;
FOR line IN SELECT * FROM jsonb_array_elements(payload->'lines') LOOP
SELECT * INTO p FROM products WHERE id=(line->>'product_id')::uuid AND owner_id=uid FOR UPDATE; q:=(line->>'qty_milli')::bigint; rate:=(line->>'rate_paise')::bigint; amount:=floor((q::numeric*rate+500)/1000);
IF p.stock_milli<q THEN IF coalesce((prefs->>'allow_negative_stock')::boolean,true)=false THEN RAISE EXCEPTION 'Not enough stock for %',p.name; END IF; warnings:=warnings||jsonb_build_array(p.name); END IF;
INSERT INTO bill_items(owner_id,bill_id,product_id,product_name,unit,qty_milli,rate_paise,cost_paise,tax_bp,taxable_paise,tax_paise,line_total_paise) VALUES(uid,bid,p.id,p.name,p.unit,q,rate,p.purchase_price_paise,CASE WHEN gst THEN p.gst_rate_bp ELSE 0 END,amount,CASE WHEN gst THEN floor((amount::numeric*p.gst_rate_bp+5000)/10000) ELSE 0 END,amount);
UPDATE products SET stock_milli=stock_milli-q WHERE id=p.id; INSERT INTO stock_movements(owner_id,product_id,type,qty_delta_milli,ref_type,ref_id) VALUES(uid,p.id,'SALE',-q,'bill',bid);
END LOOP;
IF initial>0 THEN INSERT INTO payments(owner_id,customer_id,amount_paise,mode,paid_on,reference) VALUES(uid,cid,initial,coalesce(payload->>'mode','CASH'),dt,billnum); END IF;
PERFORM reallocate_payments(cid); RETURN jsonb_build_object('id',bid,'bill_no',billnum,'warnings',warnings);
ELSIF action='payment' THEN
cid:=(payload->>'customer_id')::uuid; IF NOT EXISTS(SELECT 1 FROM customers WHERE id=cid AND owner_id=uid) THEN RAISE EXCEPTION 'Customer not found'; END IF;
INSERT INTO payments(owner_id,customer_id,amount_paise,mode,paid_on,reference) VALUES(uid,cid,(payload->>'amount_paise')::bigint,payload->>'mode',coalesce((payload->>'paid_on')::date,current_date),coalesce(payload->>'reference','')) RETURNING id INTO pid;
PERFORM reallocate_payments(cid); RETURN jsonb_build_object('id',pid);
ELSIF action='cancel_bill' THEN
SELECT * INTO b FROM bills WHERE id=(payload->>'id')::uuid AND owner_id=uid FOR UPDATE; IF NOT FOUND THEN RAISE EXCEPTION 'Bill not found'; END IF; IF b.status='CANCELLED' THEN RAISE EXCEPTION 'Bill already cancelled'; END IF; IF length(trim(coalesce(payload->>'reason','')))=0 THEN RAISE EXCEPTION 'Enter a cancellation reason'; END IF;
FOR line IN SELECT to_jsonb(i) FROM bill_items i WHERE bill_id=b.id AND owner_id=uid LOOP
UPDATE products SET stock_milli=stock_milli+(line->>'qty_milli')::bigint WHERE id=(line->>'product_id')::uuid AND owner_id=uid;
INSERT INTO stock_movements(owner_id,product_id,type,qty_delta_milli,ref_type,ref_id,reason) VALUES(uid,(line->>'product_id')::uuid,'SALE_CANCEL',(line->>'qty_milli')::bigint,'bill',b.id,payload->>'reason'); END LOOP;
UPDATE bills SET status='CANCELLED',paid_paise=0,cancelled_at=now(),cancel_reason=payload->>'reason' WHERE id=b.id; PERFORM reallocate_payments(b.customer_id); RETURN jsonb_build_object('id',b.id);
ELSIF action='void_payment' THEN
SELECT customer_id INTO cid FROM payments WHERE id=(payload->>'id')::uuid AND owner_id=uid AND NOT is_void; IF NOT FOUND THEN RAISE EXCEPTION 'Payment not found'; END IF;
UPDATE payments SET is_void=true,void_reason=payload->>'reason' WHERE id=(payload->>'id')::uuid AND owner_id=uid; PERFORM reallocate_payments(cid); RETURN jsonb_build_object('id',payload->>'id');
ELSIF action='adjust_stock' THEN
pid:=(payload->>'product_id')::uuid; q:=(payload->>'qty_delta_milli')::bigint; IF trim(coalesce(payload->>'reason',''))='' THEN RAISE EXCEPTION 'A reason is required'; END IF;
UPDATE products SET stock_milli=stock_milli+q WHERE id=pid AND owner_id=uid; IF NOT FOUND THEN RAISE EXCEPTION 'Product not found'; END IF;
INSERT INTO stock_movements(owner_id,product_id,type,qty_delta_milli,reason) VALUES(uid,pid,'ADJUST',q,payload->>'reason'); RETURN jsonb_build_object('id',pid);
ELSIF action='product' THEN
INSERT INTO products(owner_id,name,brand,category,unit,purchase_price_paise,selling_price_paise,mrp_paise,stock_milli,reorder_level_milli,gst_rate_bp) VALUES(uid,payload->>'name',coalesce(payload->>'brand',''),coalesce(payload->>'category',''),payload->>'unit',(payload->>'purchase_price_paise')::bigint,(payload->>'selling_price_paise')::bigint,coalesce((payload->>'mrp_paise')::bigint,0),coalesce((payload->>'stock_milli')::bigint,0),coalesce((payload->>'reorder_level_milli')::bigint,0),coalesce((payload->>'gst_rate_bp')::int,0)) RETURNING id INTO pid;
INSERT INTO stock_movements(owner_id,product_id,type,qty_delta_milli,reason) VALUES(uid,pid,'OPENING',coalesce((payload->>'stock_milli')::bigint,0),'Opening stock'); RETURN jsonb_build_object('id',pid);
ELSIF action='purchase' THEN
IF payload->>'supplier_id' IS NOT NULL AND NOT EXISTS(SELECT 1 FROM suppliers WHERE id=(payload->>'supplier_id')::uuid AND owner_id=uid) THEN RAISE EXCEPTION 'Supplier not found'; END IF;
IF jsonb_array_length(payload->'lines')=0 THEN RAISE EXCEPTION 'Add items'; END IF;
INSERT INTO purchases(owner_id,supplier_id,invoice_no,purchase_date,paid_paise) VALUES(uid,(payload->>'supplier_id')::uuid,coalesce(payload->>'invoice_no',''),coalesce((payload->>'purchase_date')::date,current_date),coalesce((payload->>'paid_paise')::bigint,0)) RETURNING id INTO purid;
FOR line IN SELECT * FROM jsonb_array_elements(payload->'lines') LOOP
pid:=(line->>'product_id')::uuid; q:=(line->>'qty_milli')::bigint; cost:=(line->>'cost_paise')::bigint; IF q<=0 OR cost<0 THEN RAISE EXCEPTION 'Invalid purchase quantity or cost'; END IF;
UPDATE products SET stock_milli=stock_milli+q,purchase_price_paise=cost WHERE id=pid AND owner_id=uid; IF NOT FOUND THEN RAISE EXCEPTION 'Product not found'; END IF;
amount:=floor((q::numeric*cost+500)/1000); subtotal:=subtotal+amount;
INSERT INTO purchase_items(owner_id,purchase_id,product_id,qty_milli,cost_paise,line_total_paise) VALUES(uid,purid,pid,q,cost,amount);
INSERT INTO stock_movements(owner_id,product_id,type,qty_delta_milli,ref_type,ref_id) VALUES(uid,pid,'PURCHASE',q,'purchase',purid); END LOOP;
IF coalesce((payload->>'paid_paise')::bigint,0)>subtotal THEN RAISE EXCEPTION 'Payment exceeds purchase'; END IF;
UPDATE purchases SET total_paise=subtotal WHERE id=purid; RETURN jsonb_build_object('id',purid);
ELSE RAISE EXCEPTION 'Unknown operation'; END IF;
END $$;
REVOKE ALL ON FUNCTION public.wholesale_action(text,jsonb) FROM PUBLIC,anon; GRANT EXECUTE ON FUNCTION public.wholesale_action(text,jsonb) TO authenticated;