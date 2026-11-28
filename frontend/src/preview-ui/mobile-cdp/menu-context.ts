import { createContext } from "react";

/** Connects the isolated mobile presentation to AppShell's existing drawer. */
export const LeaderMobileMenuContext = createContext<
  ((trigger: HTMLButtonElement | null) => void) | null
>(null);
export const LEADER_MOBILE_QUERY = "(max-width: 767px)";

/** Shared presentation on phone and desktop; tablet keeps its current layout. */
export const LEADER_SHARED_DESIGN_QUERY = "(max-width: 767px), (min-width: 1024px)";
