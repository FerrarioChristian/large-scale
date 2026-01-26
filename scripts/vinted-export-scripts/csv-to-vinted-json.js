#!/usr/bin/env node

/**
 * Script per trasformare i dati CSV delle vendite Vinted in formato JSON
 *
 * Usage:
 *   node csv-to-vinted-json.js <input.csv> <output.json>
 *
 * Example:
 *   node csv-to-vinted-json.js vinted-sales.csv vinted-sales.json
 */

const fs = require('fs');
const path = require('path');
const { parse } = require('csv-parse/sync');

// Funzione per generare dati di default per i campi mancanti
function generateDefaults() {
  return {
    status: 1, // Status: completato
    offerId: Math.floor(Math.random() * 1000000000),
    packageSizeId: 1, // Small package
    customShipmentPrice: null,
  };
}

// Funzione per parsare il campo vintedItems se è una stringa JSON
function parseVintedItems(vintedItemsString) {
  if (!vintedItemsString) return [];

  try {
    const parsed = JSON.parse(vintedItemsString);
    return Array.isArray(parsed) ? parsed : [parsed];
  } catch (e) {
    console.error('Error parsing vintedItems:', e.message);
    return [];
  }
}

// Funzione per parsare il campo sale_items se è una stringa JSON
function parseSaleItems(saleItemsString) {
  if (!saleItemsString || saleItemsString === '[]') return [];

  try {
    const parsed = JSON.parse(saleItemsString);
    return Array.isArray(parsed) ? parsed : [];
  } catch (e) {
    console.error('Error parsing sale_items:', e.message);
    return [];
  }
}

// Funzione per trasformare una riga CSV in oggetto VintedSale
function transformRow(row) {
  const defaults = generateDefaults();
  const vintedItems = parseVintedItems(row.vinted_items_json);
  const saleItems = parseSaleItems(row.sale_items);

  // Combina vintedItems con saleItems per creare la lista completa di items
  const items = saleItems.length > 0
    ? saleItems.map((saleItem, index) => ({
        id: saleItem.product_item_id || (1000000 + index),
        title: saleItem.product_name || 'Unknown Product',
        productModelId: saleItem.product_model_id || null,
        cexBoxId: saleItem.cex_box_id || null,
        is_reserved: false,
        is_closed: true, // Venduto quindi chiuso
        catalog_id: saleItem.category_name ? parseInt(saleItem.category_name) || 1 : 1,
        status: 'sold',
        url: `https://www.vinted.it/items/${saleItem.product_item_id || (1000000 + index)}`,
        size_title: 'Universal',
        price: {
          amount: saleItem.sale_price?.toString() || '0.00',
          currency_code: 'EUR'
        }
      }))
    : vintedItems.map((item, index) => ({
        id: item.id || (1000000 + index),
        title: item.title || 'Unknown Product',
        productModelId: item.productModelId || null,
        cexBoxId: item.cexBoxId || null,
        is_reserved: false,
        is_closed: true,
        catalog_id: item.catalog_id || 1,
        status: 'sold',
        url: item.url || `https://www.vinted.it/items/${item.id || (1000000 + index)}`,
        size_title: item.size_title || 'Universal',
        price: {
          amount: item.price?.amount || '0.00',
          currency_code: item.price?.currency_code || 'EUR'
        }
      }));

  const totalAmount = parseFloat(row.sale_price || 0);
  const fees = parseFloat(row.fees || 0);
  const sponsorshipCost = parseFloat(row.sponsorship_cost || 0);
  const packagingCost = parseFloat(row.packaging_cost || 0);
  const shippingPrice = parseFloat(row.shipping_price || 0);

  // Costruisce l'oggetto VintedSale
  const vintedSale = {
    transaction: {
      id: parseInt(row.transaction_id),
      user_msg_thread_id: parseInt(row.conversation_id),
      seller_id: parseInt(row.seller_id),
      buyer_id: parseInt(row.buyer_id),
      item_id: items[0]?.id || 1000000,
      removed_item_title: null,
      offer_id: defaults.offerId,
      status: defaults.status,
      status_updated_at: row.updated_at || row.created_at,
      debit_processed_at: row.sale_date || row.created_at,
      suspending_complaint_id: null,
      offline_verification: false,

      shipment: {
        id: parseInt(row.shipment_id),
        status: row.delivered_at ? 3 : 2, // 3 = delivered, 2 = in transit
        status_updated_at: row.delivered_at || row.updated_at,
        status_title: row.delivered_at ? 'Delivered' : 'In transit'
      },

      buyer: {
        id: parseInt(row.buyer_id),
        login: row.customer_username || `user_${row.buyer_id}`,
        country_code: 'IT',
        bundle_discount: null,
        business: false
      },

      seller: {
        id: parseInt(row.seller_id),
        login: row.vinted_account_email?.split('@')[0] || `seller_${row.seller_id}`,
        country_code: 'IT',
        bundle_discount: {
          id: parseInt(row.seller_id),
          user_id: parseInt(row.seller_id),
          enabled: false,
          minimal_item_count: 2,
          fraction: '0.05',
          discounts: [
            {
              minimal_item_count: 2,
              fraction: '0.05'
            },
            {
              minimal_item_count: 3,
              fraction: '0.10'
            }
          ]
        }
      },

      order: {
        id: parseInt(row.conversation_id),
        status: defaults.status,
        package_size_id: defaults.packageSizeId,
        custom_shipment_price: defaults.customShipmentPrice,
        currency: null,
        item_ids: items.map(item => item.id),
        package_size_selected: true,
        transaction_id: parseInt(row.transaction_id),
        user_msg_thread_id: parseInt(row.conversation_id),
        custom_shipment: false,
        title: items.length > 1
          ? `${items.length} items`
          : items[0]?.title || 'Order',
        item_count: items.length,
        items: items,
        package_size: {
          id: defaults.packageSizeId,
          code: 'small',
          title: 'Small package',
          standard: true,
          custom: false,
          education_text: 'Up to 1kg',
          name: 'Small',
          description: 'Small package up to 1kg',
          weight_description: 'Up to 1kg',
          format_description: '24x17x1 cm',
          type: 'standard'
        },
        reserved: false
      },

      offer: {
        id: defaults.offerId,
        transaction_id: parseInt(row.transaction_id),
        price: {
          amount: totalAmount.toFixed(2),
          currency_code: 'EUR'
        },
        currency: 'EUR',
        is_system: false,
        created_at: row.created_at,
        buyer_id: parseInt(row.buyer_id),
        seller_id: parseInt(row.seller_id),
        user_msg_thread_id: parseInt(row.conversation_id)
      },

      status_title: 'Completed',
      user_side: 'seller',

      service_fee: {
        amount: fees.toFixed(2),
        currency_code: 'EUR'
      },

      total_amount_without_tax: {
        amount: (totalAmount - fees).toFixed(2),
        currency_code: 'EUR'
      },

      items_count: items.length,
      title: items.length > 1
        ? `${items.length} items`
        : items[0]?.title || 'Transaction',
      item_title: items[0]?.title || 'Item'
    }
  };

  return vintedSale;
}

// Main function
function main() {
  const args = process.argv.slice(2);

  if (args.length < 2) {
    console.error('Usage: node csv-to-vinted-json.js <input.csv> <output.json>');
    console.error('Example: node csv-to-vinted-json.js vinted-sales.csv vinted-sales.json');
    process.exit(1);
  }

  const inputFile = args[0];
  const outputFile = args[1];

  // Verifica che il file CSV esista
  if (!fs.existsSync(inputFile)) {
    console.error(`Error: Input file '${inputFile}' not found`);
    process.exit(1);
  }

  console.log(`Reading CSV from: ${inputFile}`);

  // Legge il file CSV
  const csvContent = fs.readFileSync(inputFile, 'utf-8');

  // Parsa il CSV
  const records = parse(csvContent, {
    columns: true,
    skip_empty_lines: true,
    trim: true
  });

  console.log(`Found ${records.length} records`);

  // Trasforma ogni riga
  const vintedSales = records.map((row, index) => {
    try {
      return transformRow(row);
    } catch (error) {
      console.error(`Error processing row ${index + 1}:`, error.message);
      return null;
    }
  }).filter(sale => sale !== null);

  console.log(`Successfully transformed ${vintedSales.length} records`);

  // Salva il risultato in JSON
  const jsonOutput = JSON.stringify(vintedSales, null, 2);
  fs.writeFileSync(outputFile, jsonOutput, 'utf-8');

  console.log(`✓ JSON saved to: ${outputFile}`);
  console.log(`✓ Total size: ${(jsonOutput.length / 1024).toFixed(2)} KB`);
}

// Esegue lo script
if (require.main === module) {
  main();
}

module.exports = { transformRow, parseVintedItems, parseSaleItems };
