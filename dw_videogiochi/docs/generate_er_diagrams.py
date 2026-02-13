"""
Genera schemi ER (Entity-Relationship) per i 3 layer del Data Warehouse:
- Staging
- ODS
- DWH
"""

import graphviz


def er_entity(graph, name, attributes, pk=None, fk=None):
    """
    Crea un'entità ER come tabella HTML in graphviz.
    pk: lista di attributi chiave primaria
    fk: lista di attributi chiave esterna
    """
    if pk is None:
        pk = []
    if fk is None:
        fk = []

    rows = []
    rows.append(
        f'<TR><TD COLSPAN="2" BGCOLOR="#4472C4"><FONT COLOR="white"><B>{name}</B></FONT></TD></TR>'
    )
    for attr in attributes:
        prefix = ""
        color = "black"
        if attr in pk and attr in fk:
            prefix = "PK/FK "
            color = "#8B0000"
        elif attr in pk:
            prefix = "PK "
            color = "#B8860B"
        elif attr in fk:
            prefix = "FK "
            color = "#2E8B57"
        rows.append(
            f'<TR><TD ALIGN="LEFT" BGCOLOR="white"><FONT COLOR="{color}">{prefix}{attr}</FONT></TD>'
            f'<TD ALIGN="LEFT" BGCOLOR="white"> </TD></TR>'
        )

    label = '<<TABLE BORDER="1" CELLBORDER="0" CELLSPACING="0" CELLPADDING="4">'
    label += "".join(rows)
    label += "</TABLE>>"

    graph.node(name, label=label, shape="plain")


def er_relationship(graph, rel_name, entity1, entity2, card1, card2):
    """
    Crea una relazione ER con rombo e cardinalità.
    """
    rel_node = f"rel_{entity1}_{entity2}_{rel_name}"
    graph.node(
        rel_node,
        label=rel_name,
        shape="diamond",
        style="filled",
        fillcolor="#FFC000",
        fontsize="10",
        width="1.2",
        height="0.6",
    )
    graph.edge(entity1, rel_node, label=f"  {card1}  ", arrowhead="none", fontsize="9")
    graph.edge(rel_node, entity2, label=f"  {card2}  ", arrowhead="none", fontsize="9")


def generate_staging_er():
    g = graphviz.Digraph("staging_er", format="png")
    g.attr(
        rankdir="TB",
        label="Schema ER - STAGING",
        labelloc="t",
        fontsize="20",
        fontname="Helvetica-Bold",
        bgcolor="white",
        pad="0.5",
        nodesep="0.8",
        ranksep="1.2",
    )
    g.attr("node", fontname="Helvetica", fontsize="10")
    g.attr("edge", fontname="Helvetica", fontsize="9")

    # -- Entità anagrafiche --
    er_entity(g, "stg_platforms", [
        "platform_id", "platform_name", "platform_type", "created_at"
    ], pk=["platform_id"])

    er_entity(g, "stg_categories", [
        "category_id", "category_name", "created_at"
    ], pk=["category_id"])

    er_entity(g, "stg_product_models", [
        "product_model_id", "product_name", "category_id",
        "cex_box_id", "created_at", "updated_at"
    ], pk=["product_model_id"], fk=["category_id"])

    er_entity(g, "stg_customers", [
        "customer_id", "username", "email", "phone", "created_at"
    ], pk=["customer_id"])

    er_entity(g, "stg_cex_products", [
        "cex_product_id", "box_id", "product_name", "category_name",
        "platform_id", "cash_price", "exchange_price", "sell_price",
        "is_active", "loaded_at"
    ], pk=["cex_product_id"], fk=["platform_id"])

    er_entity(g, "stg_cex_prices", [
        "price_history_id", "cex_product_id", "box_id",
        "cash_price", "exchange_price", "sell_price",
        "recorded_at", "loaded_at"
    ], pk=["price_history_id"], fk=["cex_product_id"])

    # -- Acquisti manuali --
    er_entity(g, "stg_manual_purchases", [
        "purchase_id", "order_number", "purchase_date", "total_price",
        "tracking_code", "expected_arrival", "actual_arrival",
        "purchase_status", "platform_id", "loaded_at"
    ], pk=["purchase_id"], fk=["platform_id"])

    er_entity(g, "stg_manual_purchase_items", [
        "product_item_id", "purchase_id", "product_model_id",
        "product_name", "cex_box_id", "category_name",
        "unit_price", "item_status", "loaded_at"
    ], pk=["product_item_id"], fk=["purchase_id", "product_model_id"])

    # -- Vinted acquisti --
    er_entity(g, "stg_vinted_purchases", [
        "vinted_transaction_id", "purchase_id", "order_number",
        "purchase_date", "total_price", "tracking_code",
        "purchase_status", "platform_name", "loaded_at"
    ], pk=["vinted_transaction_id"], fk=["purchase_id"])

    er_entity(g, "stg_vinted_purchase_items", [
        "purchase_id", "product_item_id", "product_model_id",
        "product_name", "unit_price", "item_status"
    ], pk=["product_item_id"], fk=["purchase_id", "product_model_id"])

    # -- eBay vendite --
    er_entity(g, "stg_ebay_sales", [
        "sale_id", "sale_date", "sale_price", "fees",
        "sponsorship_cost", "packaging_cost",
        "customer_id", "platform_id", "loaded_at"
    ], pk=["sale_id"], fk=["customer_id", "platform_id"])

    er_entity(g, "stg_ebay_sale_items", [
        "sale_item_id", "sale_id", "product_item_id",
        "sale_price", "sold_at", "product_model_id",
        "unit_cost", "item_status", "purchase_id", "loaded_at"
    ], pk=["sale_item_id"], fk=["sale_id", "product_item_id", "product_model_id", "purchase_id"])

    er_entity(g, "stg_ebay_shipping", [
        "shipping_id", "sale_id", "destination",
        "shipping_price", "tracking_code", "delivered_at", "loaded_at"
    ], pk=["shipping_id"], fk=["sale_id"])

    # -- Vinted vendite --
    er_entity(g, "stg_vinted_sales", [
        "vinted_transaction_id", "sale_id", "sale_date", "sale_price",
        "fees", "sponsorship_cost", "packaging_cost",
        "customer_id", "shipping_id",
        "shipping_country_code", "shipping_price", "loaded_at"
    ], pk=["vinted_transaction_id"], fk=["sale_id", "customer_id", "shipping_id"])

    er_entity(g, "stg_vinted_sale_items", [
        "sale_id", "product_item_id", "product_model_id",
        "product_name", "sale_price", "unit_cost", "sold_at"
    ], fk=["sale_id", "product_item_id", "product_model_id"])

    # -- Relazioni --
    er_relationship(g, "appartiene", "stg_product_models", "stg_categories", "N", "1")
    er_relationship(g, "ha_prezzi", "stg_cex_products", "stg_cex_prices", "1", "N")

    er_relationship(g, "contiene", "stg_manual_purchases", "stg_manual_purchase_items", "1", "N")
    er_relationship(g, "contiene", "stg_vinted_purchases", "stg_vinted_purchase_items", "1", "N")

    er_relationship(g, "contiene", "stg_ebay_sales", "stg_ebay_sale_items", "1", "N")
    er_relationship(g, "spedisce", "stg_ebay_sales", "stg_ebay_shipping", "1", "1")

    er_relationship(g, "contiene", "stg_vinted_sales", "stg_vinted_sale_items", "1", "N")

    return g


def generate_ods_er():
    g = graphviz.Digraph("ods_er", format="png")
    g.attr(
        rankdir="TB",
        label="Schema ER - ODS (Schema Riconciliato 3NF)",
        labelloc="t",
        fontsize="20",
        fontname="Helvetica-Bold",
        bgcolor="white",
        pad="0.5",
        nodesep="0.8",
        ranksep="1.2",
    )
    g.attr("node", fontname="Helvetica", fontsize="10")
    g.attr("edge", fontname="Helvetica", fontsize="9")

    er_entity(g, "platform", [
        "platform_id", "platform_name", "platform_type",
        "commission_rate", "created_at"
    ], pk=["platform_id"])

    er_entity(g, "category", [
        "category_id", "category_name", "created_at"
    ], pk=["category_id"])

    er_entity(g, "product", [
        "product_id", "product_name", "category_id",
        "sku", "cex_box_id", "created_at", "updated_at"
    ], pk=["product_id"], fk=["category_id"])

    er_entity(g, "customer", [
        "customer_id", "username", "email", "phone",
        "source_platform", "created_at"
    ], pk=["customer_id"])

    er_entity(g, "geography", [
        "geo_id", "country_code", "country_name",
        "city", "postal_code", "shipping_zone", "created_at"
    ], pk=["geo_id"])

    er_entity(g, "purchase", [
        "purchase_id", "platform_id", "order_number",
        "purchase_date", "total_amount", "status",
        "tracking_code", "expected_arrival", "actual_arrival",
        "source_geo_id", "created_at", "updated_at"
    ], pk=["purchase_id"], fk=["platform_id", "source_geo_id"])

    er_entity(g, "purchase_item", [
        "item_id", "purchase_id", "product_id",
        "unit_price", "status", "created_at", "updated_at"
    ], pk=["item_id"], fk=["purchase_id", "product_id"])

    er_entity(g, "sale", [
        "sale_id", "platform_id", "customer_id",
        "sale_date", "total_amount", "fees",
        "packaging_cost", "sponsorship_cost",
        "created_at", "updated_at"
    ], pk=["sale_id"], fk=["platform_id", "customer_id"])

    er_entity(g, "sale_item", [
        "sale_item_id", "sale_id", "item_id",
        "sale_price", "sold_at", "created_at"
    ], pk=["sale_item_id"], fk=["sale_id", "item_id"])

    er_entity(g, "shipping", [
        "shipping_id", "sale_id", "tracking_code",
        "carrier", "dest_geo_id", "price",
        "shipped_at", "delivered_at", "created_at"
    ], pk=["shipping_id"], fk=["sale_id", "dest_geo_id"])

    er_entity(g, "cex_price", [
        "price_id", "product_id", "cash_price",
        "exchange_price", "sell_price",
        "recorded_at", "created_at", "updated_at"
    ], pk=["price_id"], fk=["product_id"])

    # Relazioni
    er_relationship(g, "classifica", "product", "category", "N", "1")
    er_relationship(g, "ha_storico", "product", "cex_price", "1", "N")

    er_relationship(g, "su_piattaforma", "purchase", "platform", "N", "1")
    er_relationship(g, "da_origine", "purchase", "geography", "N", "1")
    er_relationship(g, "contiene", "purchase", "purchase_item", "1", "N")
    er_relationship(g, "di_prodotto", "purchase_item", "product", "N", "1")

    er_relationship(g, "su_piattaforma", "sale", "platform", "N", "1")
    er_relationship(g, "a_cliente", "sale", "customer", "N", "1")
    er_relationship(g, "contiene", "sale", "sale_item", "1", "N")
    er_relationship(g, "collega_item", "sale_item", "purchase_item", "N", "1")

    er_relationship(g, "spedisce", "sale", "shipping", "1", "1")
    er_relationship(g, "verso_dest", "shipping", "geography", "N", "1")

    return g


def generate_dwh_er():
    g = graphviz.Digraph("dwh_er", format="png")
    g.attr(
        rankdir="TB",
        label="Schema ER - DWH (Star Schema)",
        labelloc="t",
        fontsize="20",
        fontname="Helvetica-Bold",
        bgcolor="white",
        pad="0.5",
        nodesep="0.8",
        ranksep="1.5",
    )
    g.attr("node", fontname="Helvetica", fontsize="10")
    g.attr("edge", fontname="Helvetica", fontsize="9")

    # Dimensioni
    er_entity(g, "dim_tempo", [
        "date_sk", "full_date", "day_of_week", "day_name",
        "day_of_month", "week_of_year", "month_number",
        "month_name", "quarter", "year",
        "is_weekend", "is_holiday"
    ], pk=["date_sk"])

    er_entity(g, "dim_prodotto", [
        "product_sk", "product_id", "product_name",
        "category_id", "category_name", "sku",
        "cex_box_id", "shop_price",
        "cex_cash_price", "cex_exchange_price", "cex_sell_price",
        "effective_date", "expiration_date", "is_current"
    ], pk=["product_sk"])

    er_entity(g, "dim_piattaforma", [
        "platform_sk", "platform_id", "platform_name",
        "platform_type", "commission_rate"
    ], pk=["platform_sk"])

    er_entity(g, "dim_geografia", [
        "geography_sk", "geo_id", "country_code",
        "country_name", "city", "postal_code", "shipping_zone"
    ], pk=["geography_sk"])

    er_entity(g, "dim_cliente", [
        "customer_sk", "customer_id", "username", "email",
        "customer_segment", "first_purchase_date",
        "lifetime_value", "total_orders",
        "effective_date", "expiration_date", "is_current"
    ], pk=["customer_sk"])

    # Fact tables
    er_entity(g, "fact_sales", [
        "sale_line_sk", "date_sk", "product_sk",
        "platform_sk", "geography_sk",
        "sale_id", "sale_item_id", "customer_id",
        "sale_price", "unit_cost", "gross_profit",
        "fees", "packaging_cost", "sponsorship_cost",
        "shipping_cost", "net_profit",
        "quantity", "days_in_inventory", "updated_at"
    ], pk=["sale_line_sk"], fk=["date_sk", "product_sk", "platform_sk", "geography_sk"])

    er_entity(g, "fact_purchases", [
        "purchase_line_sk", "purchase_date_sk", "arrival_date_sk",
        "product_sk", "platform_sk", "supplier_geo_sk",
        "purchase_id", "item_id", "order_number",
        "unit_price", "quantity",
        "days_to_arrival", "arrival_delay",
        "purchase_status", "item_status", "updated_at"
    ], pk=["purchase_line_sk"], fk=["purchase_date_sk", "arrival_date_sk", "product_sk", "platform_sk", "supplier_geo_sk"])

    # Relazioni fact_sales
    er_relationship(g, "quando", "fact_sales", "dim_tempo", "N", "1")
    er_relationship(g, "cosa", "fact_sales", "dim_prodotto", "N", "1")
    er_relationship(g, "dove_venduto", "fact_sales", "dim_piattaforma", "N", "1")
    er_relationship(g, "dove_spedito", "fact_sales", "dim_geografia", "N", "1")

    # Relazioni fact_purchases
    er_relationship(g, "data_acquisto", "fact_purchases", "dim_tempo", "N", "1")
    er_relationship(g, "prodotto", "fact_purchases", "dim_prodotto", "N", "1")
    er_relationship(g, "piattaforma", "fact_purchases", "dim_piattaforma", "N", "1")
    er_relationship(g, "origine", "fact_purchases", "dim_geografia", "N", "1")

    return g


if __name__ == "__main__":
    output_dir = "/Users/ferra/Developing/ids-group/warehouse/dw_videogiochi/docs"

    print("Generazione schema ER Staging...")
    g1 = generate_staging_er()
    g1.render(f"{output_dir}/er_staging", cleanup=True)
    print(f"  -> {output_dir}/er_staging.png")

    print("Generazione schema ER ODS...")
    g2 = generate_ods_er()
    g2.render(f"{output_dir}/er_ods", cleanup=True)
    print(f"  -> {output_dir}/er_ods.png")

    print("Generazione schema ER DWH...")
    g3 = generate_dwh_er()
    g3.render(f"{output_dir}/er_dwh", cleanup=True)
    print(f"  -> {output_dir}/er_dwh.png")

    print("\nTutti gli schemi ER generati con successo!")
