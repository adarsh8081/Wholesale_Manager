import { createFileRoute } from "@tanstack/react-router";
import { LiveWorkspace } from "@/components/wholesale/workspace";
import { businessQuery } from "@/lib/wholesale/queries";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/_authenticated/app/reports")({
  head: () => pageHead("Reports", "Sales, gross profit, stock valuation and customer reports."),
  loader: ({ context }) => context.queryClient.ensureQueryData(businessQuery()),
  component: () => <LiveWorkspace view="reports" />,
});
