# SPDX-License-Identifier: GPL-3.0-or-later
# Copyright © 2026 The TokTok team
"""List the UI for screen readers.

Kivy draws everything itself and tells the system nothing. We give platforms
with accessibility services each button, switch, text field and text, with its
place on screen.
"""
from __future__ import annotations

import itertools
import re
import weakref
from dataclasses import dataclass
from enum import Enum

from kivy.core.window import Window
from kivy.uix.behaviors import ButtonBehavior
from kivy.uix.label import Label
from kivy.uix.textinput import TextInput
from kivy.uix.widget import Widget

from pytox_client.ui.widgets import ToggleSwitch


class Role(Enum):
    BUTTON = "button"
    SWITCH = "switch"
    TEXT_FIELD = "text_field"
    TEXT = "text"


@dataclass(frozen=True)
class Node:
    """A widget as screen readers see it."""

    # We keep it for the widget from one list to the next.
    id: int
    role: Role
    text: str
    # Window pixels from the top left.
    left: int
    top: int
    right: int
    bottom: int
    checked: bool = False


# Kivy markup, e.g. [b]...[/b] in labels with markup on.
_MARKUP = re.compile(r"\[/?[a-z_]+(=[^\]]*)?\]")


class Accessibility:
    """List the widgets on screen and activate them by ID."""

    def __init__(self) -> None:
        self._ids: weakref.WeakKeyDictionary[Widget, int] = (
            weakref.WeakKeyDictionary())
        self._widgets: weakref.WeakValueDictionary[int, Widget] = (
            weakref.WeakValueDictionary())
        self._next_id = itertools.count(1)

    def nodes(self) -> list[Node]:
        """Get the nodes of the window or of a dialog on top."""
        nodes: list[Node] = []
        if Window.children:
            self._walk(Window.children[0], nodes)
        return nodes

    def activate(self, node_id: int) -> bool:
        """Act like a tap: press a button or switch, or focus a text field."""
        widget = self._widgets.get(node_id)
        if isinstance(widget, ButtonBehavior) and not widget.disabled:
            widget.trigger_action(duration=0)
            return True
        if isinstance(widget, TextInput) and not widget.disabled:
            widget.focus = True
            return True
        return False

    def _id(self, widget: Widget) -> int:
        node_id = self._ids.get(widget)
        if node_id is None:
            node_id = next(self._next_id)
            self._ids[widget] = node_id
            self._widgets[node_id] = widget
        return node_id

    def _walk(self, widget: Widget, nodes: list[Node]) -> None:
        if (widget.opacity <= 0 or widget.width <= 0 or widget.height <= 0
                or _hidden(widget)):
            return
        if isinstance(widget, ButtonBehavior):
            # Screen readers read a button as one item. Name it after the label
            # or the text in it.
            name = getattr(widget, "accessibility_label", "") or ", ".join(
                _texts(widget))
            if isinstance(widget, ToggleSwitch):
                self._add(widget, Role.SWITCH, name, nodes, widget.checked)
            else:
                self._add(widget, Role.BUTTON, name, nodes)
            return
        if isinstance(widget, TextInput):
            self._add(widget, Role.TEXT_FIELD, widget.text or widget.hint_text,
                      nodes)
            return
        if isinstance(widget, Label) and (text := _label_text(widget)):
            self._add(widget, Role.TEXT, text, nodes)
        # Kivy keeps children in reverse order of adding.
        for child in reversed(widget.children):
            self._walk(child, nodes)

    def _add(self, widget: Widget, role: Role, text: str, nodes: list[Node],
             checked: bool = False) -> None:
        x, y = widget.to_window(*widget.pos)
        left, right = max(0, x), min(Window.width, x + widget.width)
        top = max(0, Window.height - (y + widget.height))
        bottom = min(Window.height, Window.height - y)
        # Skip widgets that are scrolled out of the window.
        if left >= right or top >= bottom:
            return
        nodes.append(Node(self._id(widget), role, text, int(left), int(top),
                          int(right), int(bottom), checked))


def _label_text(label: Label) -> str:
    text: str = label.text
    if label.markup:
        text = _MARKUP.sub("", text)
    return text.strip()


def _hidden(widget: Widget) -> bool:
    return bool(getattr(widget, "accessibility_hidden", False))


def _texts(widget: Widget) -> list[str]:
    """Get the text of the labels in a widget, in order."""
    texts: list[str] = []
    if _hidden(widget):
        return texts
    if isinstance(widget, Label) and (text := _label_text(widget)):
        texts.append(text)
    for child in reversed(widget.children):
        texts.extend(_texts(child))
    return texts
