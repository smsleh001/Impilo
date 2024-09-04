/**
 * ContactPoint DataWeave library contains functions used for converting HealthCloud data into FHIR format.
 */

%dw 2.0
import processCodeMap from dwl::Context::CodeMapper
import * from dw::Runtime

fun normalize (payload) = processCodeMap(fixResourceAddresses(doPhones(payload), false))
fun normalize (payload, singleAddress) = processCodeMap(fixResourceAddresses(doPhones(payload),singleAddress))

fun fixResourceAddresses (payload) = fixResourceAddresses(payload,false)
fun fixResourceAddresses (payload, singleAddress) = payload - "address" ++ if(payload.address != null)({"address": doAddress(payload, singleAddress)}) else {}

fun doPhones(payload) = if(payload.telecom?)(
    (payload - "telecom") ++ {"telecom": ((payload.telecom filter ((item) -> (if((lower(item.system)) == "phone") ((item.value replace " " with "") matches  /^(?:\+27|0|27)[1-8][0-9]{8}$/) else true))) filter (t) -> !isEmpty(t.value)) map (v) -> {
        "system": v.system,
        "value": v.value,
        "use": if(isEmpty(v.use)) "home" else v.use
    }})
else  payload

fun doAddress(payload, singleAddress) = do {
	var isArray = payload.address is Array
    var address = if(isArray and singleAddress) (payload.address[0]) else (payload.address) 
    ---
    if(isArray and !singleAddress)(
        address map (v,i) -> 
        {
            use: v.use,
            "type": if(!isEmpty(v."type")) v."type" else "other",
            line: if(v.line == null or isEmpty(v.line)) (["undefined"]) else (v.line map (v) -> if (v == null)("undefined") else trim(v)),
            city: trim(v.city),
            district: trim(v.district),
            state: trim(v.state),
            postalCode: trim(v.postalCode),
            country: trim(v.country),
            text: trim(v.text)
        } filterObject $ != null
    ) else(
        {
            use: address.use,
            "type": if(!isEmpty(address."type")) address."type" else "other",
            line: if(address.line == null or isEmpty(address.line)) (["undefined"]) else (address.line map (v) -> if (v == null)("undefined") else trim(v)),
            city: trim(address.city),
            district: trim(address.district),
            state: trim(address.state),
            postalCode: trim(address.postalCode),
            country: trim(address.country),
            text: trim(address.text)
        } filterObject $ != null
    )
}