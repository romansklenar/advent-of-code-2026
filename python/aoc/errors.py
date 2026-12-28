"""Why a part has no result. A solution raises nothing else and never returns a silently wrong value."""


class AocError(Exception):
    """The versions of a part must agree on the class; the message is only for people."""

    kind: str


class NoAnswer(AocError):  # noqa: N818 - an outcome of a puzzle, not a mistake
    """The input is well-formed but has no answer (e.g. fewer than three distinct IDs on day 1)."""

    kind = "no answer"


class Malformed(AocError):  # noqa: N818
    """The input breaks the puzzle's format."""

    kind = "malformed input"


class Unsupported(AocError):  # noqa: N818
    """A well-formed input this solution does not handle: a shape outside the day's model, or a search that
    would take too much time or memory."""

    kind = "unsupported input"
