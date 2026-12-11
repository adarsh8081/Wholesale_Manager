import { createFileRoute } from "@tanstack/react-router";
import { DemoWorkspace } from "@/components/wholesale/workspace";
import { pageHead } from "@/lib/wholesale/metadata";
export const Route = createFileRoute("/suppliers")({
  head: () => pageHead("Sample · Suppliers", "Manage suppliers and amounts payable."),
  component: () => <DemoWorkspace view="suppliers" />,
});
