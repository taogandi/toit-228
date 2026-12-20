/**
 * WhatsApp contact links. Renters contact owners directly on WhatsApp: there
 * is no in-site messaging.
 */

import { isCanonicalPhone } from "./phone";

/** https://wa.me/<number>?text=<prefilled message> */
export function buildWhatsAppUrl(phone: string, text?: string): string {
  if (!isCanonicalPhone(phone)) {
    throw new RangeError("WhatsApp links need a phone number in canonical format (digits with country code)");
  }
  const url = `https://wa.me/${phone}`;
  return text ? `${url}?text=${encodeURIComponent(text)}` : url;
}

/** The French message prefilled when a renter taps the WhatsApp button. */
export function buildListingInquiryMessage(listing: { title: string; url: string }): string {
  return `Bonjour, je suis intéressé(e) par votre annonce « ${listing.title} » vue sur toit228 : ${listing.url}`;
}
