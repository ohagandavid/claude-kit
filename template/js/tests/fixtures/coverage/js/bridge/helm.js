'use strict';
// The bridge: the helm, and the lamp that signals a port.
const HELM = { heading: 0, lamp: false };
function steer(by) { HELM.heading = (HELM.heading + by + 360) % 360; return HELM.heading; }
function signal() { HELM.lamp = !HELM.lamp; return HELM.lamp; }
