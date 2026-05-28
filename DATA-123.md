# DATA-123 — Revenue reconciliation off by ~$X

**Reporter:** Jamie (finance analytics)
**Assignee:** you

Hi —

Live revenue from real merchants is coming in below what our Stripe captures
report by a meaningful margin. Our captures show **$12,989,886.01**
of revenue from real merchants in the relevant period; `order_fact.revenue`
is summing to less than that.

Can you take a look at `order_fact`? Numbers feel off and finance close is next week.

— Jamie

Finance needs net revenue. Your task is to put together a plan for how data engineering would model refunds — surface refund totals on `order_fact` and per-line refund amounts on `order_line_fact`. 
Before we make changes, we want to walk finance analytics through the plan and explain the major modeling decisions.