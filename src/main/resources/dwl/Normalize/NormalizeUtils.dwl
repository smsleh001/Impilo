/**
 * ContactPoint DataWeave library contains functions used for converting HealthCloud data into FHIR format.
 */

%dw 2.0
import processCodeMap from dwl::Context::CodeMapper
import * from dw::Runtime

fun normalize (payload) = processCodeMap(fixResourceAddresses(payload, false))
fun normalize (payload, singleAddress) = processCodeMap(fixResourceAddresses(payload,singleAddress))

fun fixResourceAddresses (payload) = fixResourceAddresses(payload,false)
fun fixResourceAddresses (payload, singleAddress) = payload - "address" ++ if(payload.address != null)({"address": doAddress(payload, singleAddress)}) else {}


fun doAddress(payload, singleAddress) = do {
	var isArray = payload.address is Array
    var address = if(isArray and singleAddress) (payload.address[0]) else (payload.address) 
    ---
    if(isArray and !singleAddress)(
        address map (v,i) -> 
        {
            use: v.use,
            "type": v."type",
            line: if(v.line == null or isEmpty(v.line)) (["undefined"]) else (v.line map (v) -> if (v == null)("undefined") else trim(v)),
            city: trim(v.city),
            district: trim(v.district),
            state: trim(v.state),
            postalCode: trim(v.postalCode),
            country: trim(v.country)
        } filterObject $ != null
    ) else(
        {
            use: address.use,
            "type": address."type",
            line: if(address.line == null or isEmpty(address.line)) (["undefined"]) else (address.line map (v) -> if (v == null)("undefined") else trim(v)),
            city: trim(address.city),
            district: trim(address.district),
            state: trim(address.state),
            postalCode: trim(address.postalCode),
            country: trim(address.country)
        } filterObject $ != null
    )
}