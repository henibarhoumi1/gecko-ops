import { createContext, useContext } from "react";
import { useStore, type Store } from "../data/store";

export const StoreContext = createContext<Store | null>(null);

export function useApp() {
  const store = useContext(StoreContext);
  if (!store) throw new Error("no store");
  return { store, state: useStore(store) };
}
