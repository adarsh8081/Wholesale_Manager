import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/bills")({
  head: () => pageHead("Sample · Bills", "View invoices, payments and customer balances."),
  component: () => <DemoWorkspace view="bills" />,
});
