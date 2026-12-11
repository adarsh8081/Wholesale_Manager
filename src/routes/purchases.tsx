import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/purchases")({
  head: () => pageHead("Sample · Purchases", "Track supplier invoices and incoming inventory."),
  component: () => <DemoWorkspace view="purchases" />,
});
