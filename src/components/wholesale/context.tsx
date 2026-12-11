import { createContext, useContext, useState, type ReactNode } from "react";
import { useServerFn } from "@tanstack/react-start";
import { useQueryClient } from "@tanstack/react-query";
import { toast } from "sonner";
import { performAction, saveMaster } from "@/lib/wholesale/data.functions";
import type { BusinessState } from "@/lib/wholesale/domain";
type JsonValue = string | number | boolean | null | JsonValue[] | { [key: string]: JsonValue };
export type Payload = Record<string, JsonValue>;
export type Action =
  "bill" | "payment" | "cancel_bill" | "void_payment" | "adjust_stock" | "product" | "purchase";
type BusinessContext = {
  s: BusinessState;
  live: boolean;
  busy: boolean;
  action: (action: Action, payload: Payload) => Promise<unknown>;
  master: (
    kind: "customer" | "supplier" | "product" | "settings",
    values: Payload,
    id?: string,
  ) => Promise<boolean>;
};
const Context = createContext<BusinessContext | null>(null);
export function BusinessProvider({
  s,
  live,
  children,
}: {
  s: BusinessState;
  live: boolean;
  children: ReactNode;
}) {
  const [busy, setBusy] = useState(false);
  const query = useQueryClient();
  const run = useServerFn(performAction);
  const save = useServerFn(saveMaster);
  const action = async (action: Action, payload: Payload) => {
    if (!live) {
      toast("Sign in to save changes to your business.");
      return null;
    }
    setBusy(true);
    try {
      const result = await run({ data: { action, payload } });
      await query.invalidateQueries({ queryKey: ["business"] });
      toast.success("Saved successfully");
      return result;
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not save. Please try again.");
      return null;
    } finally {
      setBusy(false);
    }
  };
  const master = async (
    kind: "customer" | "supplier" | "product" | "settings",
    values: Payload,
    id?: string,
  ) => {
    if (!live) {
      toast("Sign in to save changes to your business.");
      return false;
    }
    setBusy(true);
    try {
      await save({ data: { kind, values, ...(id ? { id } : {}) } });
      await query.invalidateQueries({ queryKey: ["business"] });
      toast.success("Saved successfully");
      return true;
    } catch (e) {
      toast.error(e instanceof Error ? e.message : "Could not save.");
      return false;
    } finally {
      setBusy(false);
    }
  };
  return <Context.Provider value={{ s, live, busy, action, master }}>{children}</Context.Provider>;
}
export function useBusiness() {
  const context = useContext(Context);
  if (!context) throw new Error("Business context missing");
  return context;
}
