fun lastModified(fromDate, toDate) = "&last-modified=ge" ++ fromDate ++ "&last-modified=le" ++ toDate

fun qparms(op : "Organization") = "&address-country=South Africa"
fun qparms(op : "Location") = {}
fun qparms(op : "Practitioner") = {}
fun qparms(op : "Patient") = {}
fun qparms(op : "RelatedPerson") = {}
fun qparms(op : "Encounter") = {}