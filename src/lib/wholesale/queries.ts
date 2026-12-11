import { queryOptions } from "@tanstack/react-query";
import { getBusiness } from "./data.functions";
export const businessQuery = () =>
  queryOptions({ queryKey: ["business"], queryFn: () => getBusiness(), staleTime: 30000 });
