-- The day a payment arrived is the day it is in Tunis. The server counts its days in London time, so for an hour after midnight
-- a deposit was written down on the day before. These are the only three functions that write "today" themselves.
alter function g.act(uuid, text, uuid, text, jsonb) set timezone = 'Africa/Tunis';
alter function g.press_offer(uuid, text, uuid, text, jsonb) set timezone = 'Africa/Tunis';
alter function g.bring(g.people, uuid, jsonb) set timezone = 'Africa/Tunis';
