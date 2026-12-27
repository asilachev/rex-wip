-- What counts as asking something of you (#4). Every text here is made up.
local support = require("test.support")
local same = support.same
local message = require("wip.message")
local asks = require("wip.asks")

local function read(said) return message.read_message { message = { content = { { type = "text", text = said } } } } end

-- Requests without a question mark
local function asked(what, sentence) same(what, asks.asks(sentence), true) end
asked("a question asks", "Shall I open a PR?")
asked("so does tell me which", "Tell me which colour you want.")
asked("and tell me when", "Run the installer and tell me when it's done.")
asked("and tell me after a step", "Once you've signed in, tell me and I'll go on.")
asked("and a word to say", "Say go and I'll start the garden page.")
asked("and if you agree", "If you agree, I'll draw the map.")
asked("and waiting on you", "**Still waiting on you:** the photo of the cat.")
asked("and waiting for your approval", "The recipe page is waiting for your approval.")
asked("and a question still open", "One question from Monday is still open: tea or coffee.")

-- Offers and descriptions
local function quiet(what, sentence) same(what, asks.asks(sentence), false) end
quiet("an offer doesn't ask", "Tell me if you'd rather have it in green.")
quiet("nor does another reading", "If you meant the other cat, tell me and I'll swap the photo.")
quiet("nor what I could do", "I can add the prices if you tell me which shop.")
quiet("nor what a check will tell", "Tonight's run will tell me whether the timer works.")
quiet("nor a word about the groups", "A row moves when it goes from running to waiting for you.")
quiet("nor waiting for something else", "I'm waiting for the tests.")
quiet("nor a report", "All 12 tests pass.")

-- In a message
local question, said = read("The cake page is ready.\n\nTell me which photo you want.")
same("a request is found", question, "Tell me which photo you want.")
same("and taken out of the message", #said, 1)
same(
  "a real question wins over a request",
  (read("Do you want the blue one?\n\nTell me when you're back.")),
  "Do you want the blue one?"
)
question, said = read("Done.\n\n**Waiting for you:**\n- The name of the boat.")
same("a heading takes its first item along", question, "**Waiting for you:** The name of the boat.")
same("and stays in the message", #said, 4)
question, said = read("Next is the copy:\n\n```\n! sh copy-photos.sh\n```\n\nIt takes a minute.")
same("a ! command is yours to run", question, "Run `! sh copy-photos.sh`")
same("and stays in the message", said[3].code[1], "! sh copy-photos.sh")
same("other code isn't", (read("```\nsh copy-photos.sh\n```")), nil)

-- In a recap
local function step(what, recap, want)
  local _, got = asks.read_recap(recap)
  same(what, got, want)
end
step("a next step after a semicolon", "The boat is painted; next, buy a sail.", "Buy a sail.")
step("your next step", "The boat is painted. Your next step is to buy a sail.", "Buy a sail.")
step("the next step is yours", "The boat is painted. The next step is yours: buy a sail.", "Buy a sail.")
step("a recap that ends on a question", "The boat is painted. Want me to buy a sail?", "Want me to buy a sail?")
local OPEN = "Two questions are still open: the name and the port."
step("a recap with an open question", OPEN, OPEN)
step("a recap that asks nothing", "The boat is painted. I'm waiting for it to dry.", nil)
local what = asks.read_recap("The boat is painted; next, buy a sail.")
same("the summary has no next step in it", what, "The boat is painted")
