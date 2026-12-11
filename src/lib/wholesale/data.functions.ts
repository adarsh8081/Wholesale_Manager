import { createServerFn } from "@tanstack/react-start";
import { requireSupabaseAuth } from "@/integrations/supabase/auth-middleware";
import { z } from "zod";
import { defaultSettings, type BusinessState } from "./domain";
import { profileSchema } from "./profile";
export const getBusiness = createServerFn({ method: "GET" })
  .middleware([requireSupabaseAuth])
  .handler(async ({ context }) => {
    const tables = [
      "products",
      "customers",
      "bills",
      "bill_items",
      "payments",
      "suppliers",
      "purchases",
      "purchase_items",
      "stock_movements",
      "payment_allocations",
    ] as const;
    const rows = await Promise.all(
      tables.map(async (table) => {
        const all = [];
        let offset = 0;
        while (true) {
          const { data, error } = await context.supabase
            .from(table)
            .select("*")
            .eq("owner_id", context.userId)
            .order("id")
            .range(offset, offset + 999);
          if (error) throw new Error(error.message);
          all.push(...data);
          if (data.length < 1000) break;
          offset += 1000;
        }
        return [table, all] as const;
      }),
    );
    const { data, error } = await context.supabase
      .from("app_settings")
      .select("value")
      .eq("owner_id", context.userId)
      .maybeSingle();
    if (error) throw new Error(error.message);
    const { data: profile, error: profileError } = await context.supabase
      .from("profiles")
      .select("id,display_name,avatar_url")
      .eq("id", context.userId)
      .maybeSingle();
    if (profileError) throw new Error(profileError.message);
    return {
      ...Object.fromEntries(rows),
      profile,
      settings: {
        ...defaultSettings,
        ...(typeof data?.value === "object" && data.value !== null && !Array.isArray(data.value)
          ? data.value
          : {}),
      },
    } as BusinessState;
  });
export const performAction = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator(
    z.object({
      action: z.enum([
        "bill",
        "payment",
        "cancel_bill",
        "void_payment",
        "adjust_stock",
        "product",
        "purchase",
      ]),
      payload: z.record(z.string(), z.json()),
    }),
  )
  .handler(async ({ data, context }) => {
    const { data: result, error } = await context.supabase.rpc("wholesale_action", {
      action: data.action,
      payload: data.payload,
    });
    if (error) throw new Error(error.message);
    return result;
  });
const masterSchema = z.object({
  kind: z.enum(["customer", "supplier", "product", "settings"]),
  id: z.string().uuid().optional(),
  values: z.record(z.string(), z.json()),
});
export const saveMaster = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator(masterSchema)
  .handler(async ({ data, context }) => {
    const v = data.values;
    if (data.kind === "settings") {
      const { error } = await context.supabase
        .from("app_settings")
        .upsert({ owner_id: context.userId, value: v });
      if (error) throw new Error(error.message);
      return { ok: true };
    }
    if (typeof v["name"] !== "string" || !v["name"].trim()) throw new Error("Name is required");
    if (data.kind === "customer") {
      const values = {
        name: v["name"],
        shop_name: String(v["shop_name"] || ""),
        phone: String(v["phone"] || ""),
        address: String(v["address"] || ""),
        area: String(v["area"] || ""),
        gstin: String(v["gstin"] || ""),
        notes: String(v["notes"] || ""),
        credit_limit_paise: Number(v["credit_limit_paise"] || 0),
        opening_balance_paise: Number(v["opening_balance_paise"] || 0),
        is_active: v["is_active"] !== false,
      };
      if (
        !Number.isSafeInteger(values.credit_limit_paise) ||
        !Number.isSafeInteger(values.opening_balance_paise)
      )
        throw new Error("Invalid amount");
      const q = data.id
        ? context.supabase
            .from("customers")
            .update(values)
            .eq("id", data.id)
            .eq("owner_id", context.userId)
        : context.supabase.from("customers").insert({ ...values, owner_id: context.userId });
      const { error } = await q;
      if (error) throw new Error(error.message);
    }
    if (data.kind === "supplier") {
      const values = {
        name: v["name"],
        phone: String(v["phone"] || ""),
        address: String(v["address"] || ""),
        gstin: String(v["gstin"] || ""),
        notes: String(v["notes"] || ""),
        opening_payable_paise: Number(v["opening_payable_paise"] || 0),
        is_active: v["is_active"] !== false,
      };
      const q = data.id
        ? context.supabase
            .from("suppliers")
            .update(values)
            .eq("id", data.id)
            .eq("owner_id", context.userId)
        : context.supabase.from("suppliers").insert({ ...values, owner_id: context.userId });
      const { error } = await q;
      if (error) throw new Error(error.message);
    }
    if (data.kind === "product") {
      if (!data.id) throw new Error("Use the product creation action");
      const values = {
        name: v["name"],
        brand: String(v["brand"] || ""),
        category: String(v["category"] || ""),
        unit: String(v["unit"] || "pkt"),
        purchase_price_paise: Number(v["purchase_price_paise"] || 0),
        selling_price_paise: Number(v["selling_price_paise"] || 0),
        mrp_paise: Number(v["mrp_paise"] || 0),
        reorder_level_milli: Number(v["reorder_level_milli"] || 0),
        gst_rate_bp: Number(v["gst_rate_bp"] || 0),
        is_active: v["is_active"] !== false,
      };
      const { error } = await context.supabase
        .from("products")
        .update(values)
        .eq("id", data.id)
        .eq("owner_id", context.userId);
      if (error) throw new Error(error.message);
    }
    return { ok: true };
  });
export const restoreBackup = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator(z.object({ backup: z.json() }))
  .handler(async ({ data, context }) => {
    const { data: result, error } = await context.supabase.rpc("restore_wholesale_backup", {
      backup: data.backup,
    });
    if (error) throw new Error(error.message);
    return result;
  });
export const saveProfile = createServerFn({ method: "POST" })
  .middleware([requireSupabaseAuth])
  .inputValidator(profileSchema)
  .handler(async ({ data, context }) => {
    const { error } = await context.supabase
      .from("profiles")
      .upsert({ id: context.userId, ...data });
    if (error) throw new Error(error.message);
    return { ok: true };
  });
