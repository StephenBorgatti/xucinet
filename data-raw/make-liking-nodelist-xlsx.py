# The Figure 5.9 valued node list (ASN 2e ch05), with Monica -> Ross marked missing,
# as an Excel fixture for xucinet's tests (Excel cannot be written from base R).
import sys
from openpyxl import Workbook
rows = [
    ["Chandler", "Joey:2", "Monica:3", "Phoebe:1"],
    ["Joey", "Chandler:1", "Monica:1", "Phoebe:1", "Rachel:2"],
    ["Monica", "Chandler:3", "Rachel:1", "Ross:NA"],
    ["Phoebe", "Chandler:1"],
    ["Rachel", "Chandler:1", "Joey:2", "Monica:1", "Phoebe:1", "Ross:3"],
    ["Ross", "Chandler:1", "Monica:2", "Rachel:3"],
]
wb = Workbook()
ws = wb.active
ws.title = "liking"
for r in rows:
    ws.append(r)
wb.save(sys.argv[1])
