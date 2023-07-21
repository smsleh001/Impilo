%dw 2.0
import * from dw::core::Strings

fun lastModified(fromDate, toDate) = "&last-modified=ge" ++ fromDate ++ "&last-modified=le" ++ toDate

fun qparms(op : "Organization") = "&address-country=South Africa"
fun qparms(op : "Location") = {}
fun qparms(op : "Practitioner") = {}
fun qparms(op : "Patient") = {}
fun qparms(op : "RelatedPerson") = {}
fun qparms(op : "Encounter") = {}

fun querifyValue(parameterValue) = if(parameterValue is Array)  joinBy(parameterValue, ",") else parameterValue

fun preProcessParameter(parameterString, parameterValue)= do {
	var replaceVar = ((parameterString substringAfter ("@")) substringBefore ("@")) replace "vars." with ""
	---
	if(!isEmpty(replaceVar))
		parameterString replace ("@" ++ replaceVar ++ "@") with querifyValue(parameterValue)
	else
		parameterString
}
/* fun preProcessParameter(parameterString)= do {
	var replaceVar = ((parameterString substringAfter ("@")) substringBefore ("@")) replace "vars." with ""
	---
	if(!isEmpty(replaceVar))
		parameterString replace ("@" ++ parameterValue ++ "@") with vars[replaceVar]
	else
		parameterString
}*/
