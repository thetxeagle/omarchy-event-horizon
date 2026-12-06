.pragma library

var maximumTimeout = 2147483

function normalize(value) {
  value = value && typeof value === "object" && !Array.isArray(value) ? value : {}
  const seconds = value.blankDelaySeconds
  const avatar = typeof value.avatarPath === "string" ? value.avatarPath : ""
  return {
    displayName: typeof value.displayName === "string" ? value.displayName.slice(0, 80).trim() : "",
    avatarPath: avatar.startsWith("/") && !avatar.startsWith("//") && avatar.length <= 4096 ? avatar : "",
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
