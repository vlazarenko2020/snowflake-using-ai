import os

import streamlit as st

from data import clear_data_cache

st.set_page_config(page_title="Avelto AI insights", page_icon=":material/insights:", layout="wide")

page = st.navigation(
    [
        st.Page(
            "app_pages/tickets.py",
            title="Support tickets",
            icon=":material/support_agent:",
        ),
        st.Page(
            "app_pages/reviews.py",
            title="Reviews",
            icon=":material/reviews:",
        ),
    ],
    position="top",
)

st.title(f"Avelto AI insights: {page.title}")

with st.sidebar:
    st.button(
        "Reload data",
        icon=":material/refresh:",
        on_click=clear_data_cache,
        help="Clear the 1-hour cache and re-read the enriched tables (no AI functions are re-run).",
    )
    st.caption(f"Snowflake connection TTL: {os.getenv('SNOWFLAKE_CONNECTION_TTL') or 'default'}")

page.run()
