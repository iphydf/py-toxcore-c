// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright © 2026 The TokTok team
package chat.tox.pytox.support;

import android.graphics.Rect;
import android.os.Build;
import android.os.Bundle;
import android.view.View;
import android.view.accessibility.AccessibilityEvent;
import android.view.accessibility.AccessibilityManager;
import android.view.accessibility.AccessibilityNodeInfo;
import android.view.accessibility.AccessibilityNodeProvider;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

/**
 * Kivy's widgets as virtual views of the view Kivy draws in, for accessibility services. The
 * widgets come from pytox_client.ui.accessibility.
 */
public final class KivyAccessibility extends View.AccessibilityDelegate {
    /** Press a widget like a tap. */
    public interface Listener {
        void onActivate(int id);
    }

    /** A widget as screen readers see it. */
    private static final class Node {
        final int id;
        final String role;
        final String text;
        /** Pixels in the host view. */
        final Rect bounds;
        final boolean checked;

        Node(JSONObject node) throws JSONException {
            id = node.getInt("id");
            role = node.getString("role");
            text = node.getString("text");
            bounds = new Rect(node.getInt("left"), node.getInt("top"), node.getInt("right"),
                    node.getInt("bottom"));
            checked = node.getBoolean("checked");
        }
    }

    private final View host;
    private final Listener listener;
    private volatile Node[] nodes = new Node[0];

    private KivyAccessibility(View host, Listener listener) {
        this.host = host;
        this.listener = listener;
    }

    /** Show the widgets that {@link #update} gets as children of the view Kivy draws in. */
    public static KivyAccessibility install(View host, Listener listener) {
        KivyAccessibility accessibility = new KivyAccessibility(host, listener);
        host.post(() -> {
            host.setImportantForAccessibility(View.IMPORTANT_FOR_ACCESSIBILITY_YES);
            host.setAccessibilityDelegate(accessibility);
        });
        return accessibility;
    }

    /** Whether an accessibility service is on, i.e. whether updates have a reader. */
    public boolean isEnabled() {
        AccessibilityManager manager = host.getContext().getSystemService(AccessibilityManager.class);
        return manager != null && manager.isEnabled();
    }

    /** Take the widgets on screen now, as a JSON array of nodes. */
    public void update(String json) throws JSONException {
        JSONArray array = new JSONArray(json);
        Node[] updated = new Node[array.length()];
        for (int i = 0; i < updated.length; i++) {
            updated[i] = new Node(array.getJSONObject(i));
        }
        nodes = updated;
        host.post(() -> host.sendAccessibilityEvent(AccessibilityEvent.TYPE_WINDOW_CONTENT_CHANGED));
    }

    @Override
    public AccessibilityNodeProvider getAccessibilityNodeProvider(View view) {
        return provider;
    }

    private final AccessibilityNodeProvider provider = new AccessibilityNodeProvider() {
        @Override
        public AccessibilityNodeInfo createAccessibilityNodeInfo(int id) {
            Node[] current = nodes;
            if (id == HOST_VIEW_ID) {
                AccessibilityNodeInfo info = nodeInfo(null);
                host.onInitializeAccessibilityNodeInfo(info);
                for (Node node : current) {
                    info.addChild(host, node.id);
                }
                return info;
            }
            Node node = find(current, id);
            if (node == null) {
                return null;
            }
            AccessibilityNodeInfo info = nodeInfo(id);
            info.setParent(host);
            info.setPackageName(host.getContext().getPackageName());
            info.setClassName(className(node.role));
            info.setText(node.text);
            info.setEnabled(true);
            info.setVisibleToUser(true);
            int[] origin = new int[2];
            host.getLocationOnScreen(origin);
            Rect bounds = new Rect(node.bounds);
            bounds.offset(origin[0], origin[1]);
            info.setBoundsInScreen(bounds);
            if (!node.role.equals("text")) {
                info.setClickable(true);
                info.setFocusable(true);
                info.addAction(AccessibilityNodeInfo.AccessibilityAction.ACTION_CLICK);
            }
            if (node.role.equals("switch")) {
                info.setCheckable(true);
                info.setChecked(node.checked);
            }
            if (node.role.equals("text_field")) {
                info.setEditable(true);
            }
            return info;
        }

        @Override
        public boolean performAction(int id, int action, Bundle arguments) {
            if (id == HOST_VIEW_ID) {
                return host.performAccessibilityAction(action, arguments);
            }
            if (action != AccessibilityNodeInfo.ACTION_CLICK || find(nodes, id) == null) {
                return false;
            }
            listener.onActivate(id);
            return true;
        }
    };

    /** Get a node for the host view, or for the widget with an ID. */
    private AccessibilityNodeInfo nodeInfo(Integer id) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            return id == null ? new AccessibilityNodeInfo(host) : new AccessibilityNodeInfo(host, id);
        }
        return id == null ? AccessibilityNodeInfo.obtain(host) : AccessibilityNodeInfo.obtain(host, id);
    }

    private static Node find(Node[] nodes, int id) {
        for (Node node : nodes) {
            if (node.id == id) {
                return node;
            }
        }
        return null;
    }

    private static String className(String role) {
        switch (role) {
            case "button":
                return "android.widget.Button";
            case "switch":
                return "android.widget.Switch";
            case "text_field":
                return "android.widget.EditText";
            default:
                return "android.widget.TextView";
        }
    }
}
