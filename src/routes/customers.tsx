import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/customers")({
  head: () =>
    pageHead("Sample · Customers", "Manage customer accounts, credit balances and statements."),
  component: () => <DemoWorkspace view="customers" />,
});
