// Dead-simple guestbook client. No framework — just fetch + the DOM.

const form = document.getElementById("guestbook-form");
const input = document.getElementById("message-input");
const list = document.getElementById("messages");

function render(messages) {
  list.replaceChildren();
  for (const m of messages) {
    const li = document.createElement("li");
    const body = document.createElement("span");
    body.className = "body";
    // Use textContent (not innerHTML) so message text can't inject markup.
    body.textContent = m.body;
    const when = document.createElement("time");
    when.className = "when";
    when.textContent = m.created_at;
    li.append(body, when);
    list.append(li);
  }
}

async function load() {
  const res = await fetch("/api/messages");
  render(await res.json());
}

form.addEventListener("submit", async (e) => {
  e.preventDefault();
  const body = input.value.trim();
  if (!body) return;
  const res = await fetch("/api/messages", {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ body }),
  });
  if (res.ok) {
    input.value = "";
    await load();
  }
});

load();
