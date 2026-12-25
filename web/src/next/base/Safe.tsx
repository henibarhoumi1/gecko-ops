import { Component, type ReactNode } from "react";
import type { Store } from "../data/store";
import { Button, Stateful } from "./pieces";
import { useWords } from "../words";

/** If a page breaks, the rest stands, and it reports itself. */
export class Safe extends Component<
  { store: Store; children: ReactNode; at?: string },
  { broke: boolean }
> {
  state = { broke: false };
  static getDerivedStateFromError() {
    return { broke: true };
  }
  componentDidCatch(error: unknown) {
    this.props.store.report(error);
  }
  componentDidUpdate(before: { at?: string }) {
    if (this.state.broke && before.at !== this.props.at) this.setState({ broke: false });
  }
  render() {
    if (!this.state.broke) return this.props.children;
    return (
      <Broke
        again={() => void this.props.store.fresh().then(() => this.setState({ broke: false }))}
      />
    );
  }
}

function Broke({ again }: { again: () => void }) {
  const w = useWords();
  return (
    <Stateful title={w.states.brokeTitle} act={<Button onClick={again}>{w.states.again}</Button>}>
      {w.states.broke}
    </Stateful>
  );
}
