import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/reports")({
  head: () =>
    pageHead("Sample · Reports", "Sales, gross profit, stock valuation and customer reports."),
  component: () => <DemoWorkspace view="reports" />,
});
