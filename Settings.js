.pragma library

var maximumTimeout = 2147483
var maximumAvatarZoom = 4

function normalizeAvatarCrop(crop) {
  if (!crop || !Number.isFinite(crop.x) || !Number.isFinite(crop.y) || !Number.isFinite(crop.zoom)
      || crop.x < 0 || crop.x > 1 || crop.y < 0 || crop.y > 1 || crop.zoom < 1 || crop.zoom > maximumAvatarZoom) {
    return null
  }
  return { x: crop.x, y: crop.y, zoom: crop.zoom }
}

function normalize(value) {
  value = value && typeof value === "object" && !Array.isArray(value) ? value : {}
  const seconds = value.blankDelaySeconds
  const path = typeof value.avatarPath === "string" ? value.avatarPath : ""
  const avatar = path.startsWith("/") && !path.startsWith("//") && path.length <= 4096 ? path : ""
  return {
    displayName: typeof value.displayName === "string" ? value.displayName.slice(0, 80).trim() : "",
    avatarPath: avatar,
    avatarCrop: avatar ? normalizeAvatarCrop(value.avatarCrop) : null,
    blankDelaySeconds: Number.isInteger(seconds) && seconds >= 0 && seconds <= maximumTimeout ? seconds : null,
    weatherEnabled: value.weatherEnabled === true,
    weatherLocation: typeof value.weatherLocation === "string" ? value.weatherLocation.slice(0, 256).trim() : ""
  }
}

function parse(text) {
  if (text.length > 32768) return normalize(null)
  try {
    return normalize(JSON.parse(text))
  } catch (error) {
    return normalize(null)
  }
}

function localImagePath(url) {
  const encoded = String(url)
  if (!encoded.startsWith("file:///")) return ""
  try {
    return normalize({ avatarPath: decodeURIComponent(encoded.slice(7)) }).avatarPath
  } catch (error) {
    return ""
  }
}

function localFileUrl(path) {
  return path ? "file://" + path.split("/").map(encodeURIComponent).join("/") : ""
}
