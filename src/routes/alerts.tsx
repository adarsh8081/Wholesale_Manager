import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/alerts")({
  head: () => pageHead("Sample · Alerts", "Follow up overdue customer payments and low stock."),
  component: () => <DemoWorkspace view="alerts" />,
});
