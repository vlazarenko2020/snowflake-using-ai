import altair as alt
import streamlit as st

from data import load_tickets

st.caption(
    "Source: AVELTO_RENTALS.SILVER.SUPPORT_TICKETS_ENRICHED. Ticket text is shown redacted only "
    "(AI_REDACT of names, emails and phone numbers). Categories come from AI_CLASSIFY."
)

tickets = load_tickets()

# ---- Filters -------------------------------------------------------------------------------
with st.sidebar:
    st.header("Ticket filters")
    channels = st.multiselect("Channel", sorted(tickets["channel"].dropna().unique()))
    statuses = st.multiselect("Status", sorted(tickets["status"].dropna().unique()))
    categories = st.multiselect("AI category", sorted(tickets["ai_category"].dropna().unique()))
    min_d, max_d = tickets["created_date"].min(), tickets["created_date"].max()
    date_range = st.date_input("Created between", value=(min_d, max_d), min_value=min_d, max_value=max_d)

df = tickets
if channels:
    df = df[df["channel"].isin(channels)]
if statuses:
    df = df[df["status"].isin(statuses)]
if categories:
    df = df[df["ai_category"].isin(categories)]
if isinstance(date_range, tuple) and len(date_range) == 2:
    df = df[(df["created_date"] >= date_range[0]) & (df["created_date"] <= date_range[1])]

if df.empty:
    st.info("No tickets match the current filters.")
    st.stop()

# ---- KPIs ----------------------------------------------------------------------------------
k1, k2, k3, k4 = st.columns(4)
k1.metric("Tickets", f"{len(df):,}")
k2.metric("Tickets with PII", f"{df['has_pii'].mean():.0%}")
k3.metric("PII items redacted", f"{int(df['pii_items'].sum()):,}")
k4.metric("AI vs source category mismatches", f"{int(df['category_mismatch'].sum()):,}")

# ---- Category volume and PII ---------------------------------------------------------------
by_cat = (
    df.groupby("ai_category")
    .agg(
        tickets=("ticket_id", "count"),
        redaction_rate=("has_pii", "mean"),
        pii_items=("pii_items", "sum"),
        names=("names", "sum"),
        emails=("emails", "sum"),
        phones=("phones", "sum"),
    )
    .reset_index()
    .sort_values("tickets", ascending=False)
)
by_cat["pii_per_ticket"] = by_cat["pii_items"] / by_cat["tickets"]

left, right = st.columns(2)
with left:
    with st.container(border=True):
        st.subheader("Tickets by AI category")
        st.altair_chart(
            alt.Chart(by_cat)
            .mark_bar()
            .encode(
                x=alt.X("tickets:Q", title="Tickets"),
                y=alt.Y("ai_category:N", sort="-x", title=None),
                tooltip=["ai_category", "tickets"],
            ),
            use_container_width=True,
        )
with right:
    with st.container(border=True):
        st.subheader("Redaction rate by category")
        st.altair_chart(
            alt.Chart(by_cat)
            .mark_bar(color="#d62728")
            .encode(
                x=alt.X("redaction_rate:Q", title="Tickets with PII", axis=alt.Axis(format="%"), scale=alt.Scale(domain=[0, 1])),
                y=alt.Y("ai_category:N", sort="-x", title=None),
                tooltip=["ai_category", alt.Tooltip("redaction_rate:Q", format=".0%"), "pii_items"],
            ),
            use_container_width=True,
        )

with st.container(border=True):
    st.subheader("PII by category")
    st.dataframe(
        by_cat[["ai_category", "tickets", "redaction_rate", "pii_items", "pii_per_ticket", "names", "emails", "phones"]],
        hide_index=True,
        use_container_width=True,
        column_config={
            "ai_category": "AI category",
            "tickets": "Tickets",
            "redaction_rate": st.column_config.ProgressColumn("Redaction rate", format="percent", min_value=0, max_value=1),
            "pii_items": "PII items",
            "pii_per_ticket": st.column_config.NumberColumn("PII per ticket", format="%.2f"),
            "names": "Names",
            "emails": "Emails",
            "phones": "Phones",
        },
    )

# ---- AI vs source category ------------------------------------------------------------------
with st.container(border=True):
    st.subheader("AI category vs source category")
    mism = df[df["category_mismatch"]]
    if mism.empty:
        st.write("AI_CLASSIFY agrees with the source category for every ticket in the current filter.")
    else:
        summary = mism.groupby(["category", "ai_category"]).size().reset_index(name="tickets")
        st.dataframe(
            summary,
            hide_index=True,
            use_container_width=True,
            column_config={"category": "Source category", "ai_category": "AI category", "tickets": "Tickets"},
        )
        with st.expander(f"Show the {len(mism)} mismatched tickets"):
            st.dataframe(
                mism[["ticket_id", "category", "ai_category", "ticket_body_redacted"]],
                hide_index=True,
                use_container_width=True,
                column_config={
                    "ticket_id": "Ticket",
                    "category": "Source category",
                    "ai_category": "AI category",
                    "ticket_body_redacted": st.column_config.TextColumn("Ticket text (redacted)", width="large"),
                },
            )

# ---- Ticket browser -----------------------------------------------------------------------
with st.container(border=True):
    st.subheader("Ticket browser")
    search = st.text_input("Search redacted ticket text", placeholder="e.g. won't start, scratch, refund")
    view = df
    if search:
        view = view[view["ticket_body_redacted"].str.contains(search, case=False, regex=False, na=False)]
    st.dataframe(
        view.sort_values("ticket_id")[
            ["ticket_id", "created_date", "channel", "status", "ai_category", "category", "pii_items", "ticket_body_redacted"]
        ],
        hide_index=True,
        use_container_width=True,
        column_config={
            "ticket_id": "Ticket",
            "created_date": "Created",
            "channel": "Channel",
            "status": "Status",
            "ai_category": "AI category",
            "category": "Source category",
            "pii_items": "PII items",
            "ticket_body_redacted": st.column_config.TextColumn("Ticket text (redacted)", width="large"),
        },
    )
    st.caption(f"{len(view):,} tickets shown.")
