// WebAuthn is confined to this sign-in page. Never put the enrollment ticket in a query string.
const ticket = location.hash.slice(1)
history.replaceState(null, "", "/")
const button = document.querySelector("button")
const statusLine = document.querySelector('[role=status]')
const mode = ticket ? "invite" : button.dataset.mode
if (ticket) button.textContent = button.dataset.register
async function post(step, data) {
  const res = await fetch(button.dataset[step], {method:"POST", signal:AbortSignal.timeout(15000), headers:{"Content-Type":"application/json"}, body:JSON.stringify(data)})
  if (!res.ok) throw Error()
  return res.json()
}
button.addEventListener("click", async () => {
  button.disabled = true
  try {
    const {id, options} = await post("begin", {ticket, mode})
    const response = mode !== "login"
      ? await navigator.credentials.create({publicKey: PublicKeyCredential.parseCreationOptionsFromJSON(options)})
      : await navigator.credentials.get({publicKey: PublicKeyCredential.parseRequestOptionsFromJSON(options)})
    await post("finish", {id, credential: JSON.stringify({rawId: response.id, ...response.toJSON().response})})
    location.replace("/")
  } catch {
    statusLine.textContent = mode === "setup"
      ? "Registration failed. Try again or reload to check if an owner has registered."
      : ticket ? statusLine.dataset.registrationError : statusLine.dataset.loginError
    button.disabled = Boolean(ticket)
  }
})
