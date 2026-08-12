import { LightningElement,api,track,wire } from 'lwc';
import getDataOnLoad from '@salesforce/apex/UploadFiscalYearController.getDataOnLoad';
import saveFiscalYearsAndMonthlyTargets from '@salesforce/apex/UploadFiscalYearController.saveFiscalYearsAndMonthlyTargets'
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class UploadFiscalYearComp extends LightningElement {
    @track headerErrors = [];
    @track showheaderErrors = false;
    @track inValidHeaderErrors = [];
    @track headerErrorMessage = '';
    @track invalidErrorString = '';
    @track headerErrorString = '';
    @track headersToDisplay = [];
    @track dataRowsToDisplay = [];
    @track dataRowsErrorMessage = 'Fill in valid data for all columns in rows : ';
    @track showRowsErrors = false;
    headers = ['Fiscal Year Name','Start Date','End Date','Monthly Target User','Monthly Target Month','Monthly Target Division Code','Monthly Target Amount'];
    @track existingFiscalYears = [];
    errorRowSet = new Set();
    @track divisionCodes = [];
    @track months = [];
    @track userNames = [];
    @track errorRowsToDisplay = [];
    @track allRowsToDisplay = [];
    @track busUntByUName = {};
    @track divCodesByBU = {};
    @track isLoading = true;
    @track paginatedRowsToDisplay = [];
    @track pageSize=5;
    @track curPageNum;
    @track disableSave = false;

    @wire(getDataOnLoad)
    wiredData({error,data}){
        if(data){
            this.existingFiscalYears = data?.fiscalYears.map(r=>({
                start:new Date(r.Start_Date__c),
                end:new Date(r.End_Date__c)
            }));
            this.months = data?.months;
            this.divisionCodes = data?.divisionCodes;
            this.userNames = data?.userNames;
            this.busUntByUName = data?.busUntByUName;
            this.divCodesByBU = data?.divCodesByBU;
            this.isLoading = false;
        }
        else if(error){
            console.log('error===>'+error);
            this.showToast(error.body.message,'Error','error');
            this.isLoading = false;
        }
    }
    isValidDate(value) {
        if (!value) return false;

        const d = new Date(value);
        if (!isNaN(d)) return true;

        const parts = value.split('-');
        if (parts.length === 3) {
            const [dd, mm, yyyy] = parts.map(p => parseInt(p, 10));
            if (!isNaN(dd) && !isNaN(mm) && !isNaN(yyyy)) {
                const test = new Date(yyyy, mm - 1, dd);
                return test.getFullYear() === yyyy && test.getMonth() === mm - 1 && test.getDate() === dd;
            }
        }
        return false;
    }



    handleTemplateDownload(){
        debugger;
        const headers = this.headers.join(',');
        const csv = headers + '\n';
        const encodedUri = 'data:text/csv;charset=utf-8,' + encodeURIComponent(csv);
        const a = document.createElement('a');
        a.href = encodedUri;
        a.target = '_self';
        a.download = 'Fiscal_Year.csv';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
    }
    handleFiscalYearUpload(){
        debugger;
        const upload = this.template.querySelector('.upload');
        upload.click();
    }
    handleFileUpload(event){
        this.headerErrorMessage = '';
        this.invalidErrorString = '';
        this.headerErrors = [];
        this.inValidHeaderErrors =[];
        this.headersToDisplay = [];
        this.dataRowsToDisplay = [];
        this.showRowsErrors = false;
        this.dataRowsErrorMessage = 'Fill in valid data for all columns in rows : ';
        this.errorRowsToDisplay = [];
        this.errorRowSet = new Set();
        this.allRowsToDisplay = [];
        this.disableSave = false;

        const file = event.target.files[0];

        if (!file) {
            console.log('No file selected');
            return;
        }

        console.log('File object:', file);

        const reader = new FileReader();

        reader.onload = () => {
            const text = reader.result;
            console.log('===== CSV FILE CONTENT =====');
            console.log(text);
            const lines = text.split(/\r\n|\n|\r/).map(l=>l.trim()).filter(l=>l.length>0);
            if(lines.length<=0){
                this.headerErrorMessage = 'No data found in the file.';
                this.showheaderErrors = true;
                return;
            }

            lines.forEach((line, index) => {
                debugger;
                if (index === 0) {
                    console.log('Header row:', line);
                    const dataHeaders = line.split(',').map(h => h.trim());
                    this.headersToDisplay = ['SI.No',...dataHeaders];
                    if(!dataHeaders.includes('Fiscal Year Name')){
                        this.headerErrors.push('Fiscal Year Name');
                    }if(!dataHeaders.includes('Start Date')){
                        this.headerErrors.push('Start Date');
                    }if(!dataHeaders.includes('End Date')){
                        this.headerErrors.push('End Date');
                    }if(!dataHeaders.includes('Monthly Target User')){
                        this.headerErrors.push('Monthly Target User');
                    }if(!dataHeaders.includes('Monthly Target Month')){
                        this.headerErrors.push('Monthly Target Month');
                    }if(!dataHeaders.includes('Monthly Target Division Code')){
                        this.headerErrors.push('Monthly Target Division Code');
                    }if(!dataHeaders.includes('Monthly Target Amount')){
                        this.headerErrors.push('Monthly Target Amount');
                    }
                    if(this.headerErrors.length==0 && dataHeaders.length==this.headers.length){
                        if(dataHeaders[0]==='Fiscal Year Name' && dataHeaders[1]==='Start Date' && dataHeaders[2]==='End Date' && dataHeaders[3]==='Monthly Target User' && dataHeaders[4]==='Monthly Target Month'&&  dataHeaders[5]==='Monthly Target Division Code' && dataHeaders[6]==='Monthly Target Amount'){
                            this.showheaderErrors= false;
                        }else {
                            this.showheaderErrors = true;

                            let msg = 'Incorrect order of headers: ';

                            if (dataHeaders[0] !== 'Fiscal Year Name') msg += '[Col 1 should be "Fiscal Year Name"] ';
                            if (dataHeaders[1] !== 'Start Date') msg += '[Col 2 should be "Start Date"] ';
                            if (dataHeaders[2] !== 'End Date') msg += '[Col 3 should be "End Date"] ';
                            if (dataHeaders[3] !== 'Monthly Target User') msg += '[Col 4 should be "Monthly Target User"] ';
                            if (dataHeaders[4] !== 'Monthly Target Month') msg += '[Col 5 should be "Monthly Target Month"] ';
                            if (dataHeaders[5] !== 'Monthly Target Division Code') msg += '[Col 6 should be "Monthly Target Division Code"] ';
                            if (dataHeaders[6] !== 'Monthly Target Amount') msg += '[Col 7 should be "Monthly Target Amount"] ';

                            this.headerErrorMessage = msg ;
                        }
                    }else {
                        this.inValidHeaderErrors = dataHeaders.filter(header => !this.headers.includes(header));
                        this.invalidErrorString  = this.inValidHeaderErrors.join(', ');
                        this.headerErrorString = this.headerErrors.join(', ');
                        if(this.headerErrors.length>0){
                            this.headerErrorMessage = 'Missing headers: ' + this.headerErrorString +'. ';
                        }if(this.inValidHeaderErrors.length>0 && dataHeaders.length>0 ){
                            this.headerErrorMessage = this.headerErrorMessage +'Invalid headers: ' + this.invalidErrorString;
                        }
                        this.showheaderErrors= true;
                    }
                    this.headerErrorMessage = this.headerErrorMessage + '.Please use the downloaded template.';
                } else {
                    let row = line.split(',').map(h => h.trim());
                    row.unshift(index);
                    this.allRowsToDisplay = [...this.allRowsToDisplay, row];

                    // if(row.length!=this.headersToDisplay.length){
                    //     this.errorRowSet.add(index);
                    //     this.showRowsErrors = true;
                    // }

                    let rowErrors = [];
                    if (!row[1]) rowErrors.push('Fiscal Year Name is required');
                    if (!row[2]) rowErrors.push('Start Date is required');
                    if (!row[3]) rowErrors.push('End Date is required');
                    if (!row[4]) rowErrors.push('Monthly Target User is required');
                    if (!row[5]) rowErrors.push('Monthly Target Month is required');
                    if (!row[6]) rowErrors.push('Monthly Target Division Code is required');
                    if (!row[7]) rowErrors.push('Monthly Target Amount is required');

                    // if (row[5] && !this.months.includes(row[5])) {
                    //     rowErrors.push('Invalid Month');
                    // }
                    if (
                            row[5] &&
                            !this.months.some(
                                month => month.toLowerCase() === row[5].toLowerCase()
                            )
                        ) {
                        rowErrors.push('Invalid Month');
                    }
                    if (row[6] && !this.divisionCodes.includes(row[6])) {
                        rowErrors.push('Invalid Division Code');
                    }
                    if (row[4] && !this.userNames.includes(row[4])) {
                        rowErrors.push('Invalid Username');
                    }
                    if(row[6] && this.divisionCodes.includes(row[6]) && this.userNames.includes(row[4])){
                        const divCode = row[6];
                        if(!divCode in this.divCodesByBU || !this.busUntByUName[row[4]].includes(this.divCodesByBU[divCode])){
                            rowErrors.push('Invalid Division Code for this User');
                        }                        
                        
                    }

                    const startDateVal = row[2]; 
                    const endDateVal   = row[3];

                    const isStartValid = this.isValidDate(startDateVal);
                    const isEndValid   = this.isValidDate(endDateVal);

                    if (!isStartValid) {
                        rowErrors.push('Invalid Start Date');
                    }

                    if (!isEndValid) {
                        rowErrors.push('Invalid End Date');
                    }

                    if (isStartValid && isEndValid) {
                        const s = this.parseDDMMYYYY(row[2]); 
                        const e = this.parseDDMMYYYY(row[3]); 

                        if (s && e && s.getTime() > e.getTime()) {
                            rowErrors.push('Start Date must be before End Date');
                        }
                    }

                    if (rowErrors.length > 0) {
                        this.showRowsErrors = true;
                        this.errorRowSet.add(index);

                        if (!this.headersToDisplay.includes('Error')) {
                            this.headersToDisplay = [...this.headersToDisplay, 'Error'];
                        }

                        row.push(rowErrors.join(' | '));
                        this.errorRowsToDisplay = [...this.errorRowsToDisplay, row];
                    }

                    console.log('Data row:', line);
                }
            });
            if(!this.showheaderErrors && this.allRowsToDisplay.length > 0){
                this.checkDataValidation(this.allRowsToDisplay);
            }

            if (this.errorRowSet.size > 0) {
                const rows = Array.from(this.errorRowSet).sort((a, b) => a - b);
                this.dataRowsErrorMessage =
                    'Fill in valid data for all columns in rows : ' + rows.join(', ');
                this.showRowsErrors = true;
            }
            setTimeout(() => {
                const pagination = this.template.querySelector('c-custom-pagination-comp');
                if (pagination) pagination.setPagination(this.pageSize);
            });
        
        };

        reader.onerror = () => {
            console.error('Error reading file');
        };

        reader.readAsText(file);
        
    }
    get hasErrorColumn () {
        return this.headersToDisplay.includes('Error');
    }
    normalizeDate(value) {
        const d = new Date(value);
        const yyyy = d.getFullYear();
        const mm = String(d.getMonth() + 1).padStart(2, '0');
        const dd = String(d.getDate()).padStart(2, '0');
        return `${yyyy}-${mm}-${dd}`;
    }
    checkDataValidation(rowsData) {
        let hasAnyError = false;

        const existingRanges = this.existingFiscalYears.map(r => ({
            start: new Date(r.start.getFullYear(), r.start.getMonth(), r.start.getDate()),
            end: new Date(r.end.getFullYear(), r.end.getMonth(), r.end.getDate())
        }));


        const excelRanges = rowsData.map(row => ({
            rowNo: row[0],
            name: row[1],
            start: this.parseDDMMYYYY(row[2]),
            end: this.parseDDMMYYYY(row[3])
        }));


        let errorColIndex = this.headersToDisplay.indexOf('Error');

        const updatedRows = rowsData.map(row => [...row]);

        const addError = (rowNo, msg) => {
            hasAnyError = true;
            this.showRowsErrors = true;
            this.errorRowSet.add(rowNo);

            if (!this.headersToDisplay.includes('Error')) {
                this.headersToDisplay = [...this.headersToDisplay, 'Error'];
                errorColIndex = this.headersToDisplay.indexOf('Error');
            }

            const idx = updatedRows.findIndex(r => r[0] === rowNo);
            if (idx !== -1) {
                if (updatedRows[idx].length <= errorColIndex) {
                    updatedRows[idx].push(msg);
                } else {
                    if (updatedRows[idx][errorColIndex]) {
                        const existing = updatedRows[idx][errorColIndex];

                        if (!existing.split(' | ').includes(msg)) {
                            updatedRows[idx][errorColIndex] = existing + ' | ' + msg;
                        }
                    } else {
                        updatedRows[idx][errorColIndex] = msg;
                    }
                }
            }
        };

        for (let i = 0; i < excelRanges.length; i++) {
            for (let j = i + 1; j < excelRanges.length; j++) {
                const a = excelRanges[i];
                const b = excelRanges[j];

                const exactSameDates =
                    a.start.getTime() === b.start.getTime() &&
                    a.end.getTime() === b.end.getTime();

                if (exactSameDates) {
                    if ((a.name || '').trim() !== (b.name || '').trim()) {
                        addError(a.rowNo, 'Same date range but different Fiscal Year Name');
                        addError(b.rowNo, 'Same date range but different Fiscal Year Name');
                    }
                    continue;
                }
                const overlaps = a.start <= b.end && a.end >= b.start;
                if (overlaps) {
                    addError(a.rowNo, 'Overlaps with another row in this file');
                    addError(b.rowNo, 'Overlaps with another row in this file');
                }
            }
        }
        excelRanges.forEach(excelRow => {
            existingRanges.forEach(existing => {
                const exactSame =
                    excelRow.start.getTime() === existing.start.getTime() &&
                    excelRow.end.getTime() === existing.end.getTime();

                const overlaps =
                    excelRow.start <= existing.end &&
                    excelRow.end >= existing.start;

                if (exactSame) {
                    addError(excelRow.rowNo, 'Fiscal Year already exists');
                } else if (overlaps) {
                    addError(excelRow.rowNo, 'Overlaps with an existing Fiscal Year');
                }
            });
        });
        const excelMTKeyMap = new Map(); 

        excelRanges.forEach(er => {
            if (!er.start || !er.end) return; 

            const row = rowsData.find(r => r[0] === er.rowNo);

            const username = (row[4] || '').trim();   
            const month    = (row[5] || '').trim();  
            const divCode  = (row[6] || '').trim();  

            const key = [
                er.start.getTime(),
                er.end.getTime(),
                username,
                month,
                divCode
            ].join('|');

            if (excelMTKeyMap.has(key)) {
                const firstRow = excelMTKeyMap.get(key);
                addError(er.rowNo, 'Duplicate Monthly Target in this file (same FY, User, Month, Division)');
                addError(firstRow, 'Duplicate Monthly Target in this file (same FY, User, Month, Division)');
            } else {
                excelMTKeyMap.set(key, er.rowNo);
            }
        });

        if (hasAnyError) {
            this.dataRowsToDisplay = updatedRows;
        }
        this.errorRowsToDisplay = [];

        const errorColIndex2 = this.headersToDisplay.indexOf('Error');
        updatedRows.forEach(r => {
            if (errorColIndex2 !== -1 && r[errorColIndex2]) {
                this.errorRowsToDisplay = [...this.errorRowsToDisplay, r];
            }
        });

    }
    parseDDMMYYYY(value) {
        if (!value) return null;
        const parts = value.split('-');
        if (parts.length !== 3) return null;

        const [dd, mm, yyyy] = parts.map(p => parseInt(p, 10));
        if (!dd || !mm || !yyyy) return null;

        const d = new Date(yyyy, mm - 1, dd);
        if (
            d.getFullYear() !== yyyy ||
            d.getMonth() !== mm - 1 ||
            d.getDate() !== dd
        ) {
            return null;
        }
        return new Date(yyyy, mm - 1, dd);
    }
   formatToYYYYMMDD(d) {
        if (typeof d === 'string') {
            const [dd, mm, yyyy] = d.split('-');
            return `${yyyy}-${mm}-${dd}`; 
        }

        const yyyy = d.getFullYear();
        const mm = String(d.getMonth() + 1).padStart(2, '0');
        const dd = String(d.getDate()).padStart(2, '0');
        return `${yyyy}-${mm}-${dd}`;
    }
    get hasErrors() {
        return this.errorRowsToDisplay && this.errorRowsToDisplay.length > 0;
    }

    get canShowSave() {
        return this.allRowsToDisplay && this.allRowsToDisplay.length > 0 && !this.hasErrors;
    }

    get canShowValidTable() {
        return this.allRowsToDisplay && this.allRowsToDisplay.length > 0 && !this.hasErrors;
    }

    get canShowErrorTable() {
        return this.hasErrors;
    }
    handleSave() {
        this.disableSave = true;
        const payload = this.prepareInsertPayload();
        console.log('payload====>'+JSON.stringify(payload));
        saveFiscalYearsAndMonthlyTargets({ payload })
        .then(() => {
            this.showToast('Success', 'Fiscal Years and Monthly Targets created successfully', 'success');
            this.headerErrorMessage = '';
            this.invalidErrorString = '';
            this.headerErrors = [];
            this.inValidHeaderErrors =[];
            this.headersToDisplay = [];
            this.dataRowsToDisplay = [];
            this.showRowsErrors = false;
            this.dataRowsErrorMessage = 'Fill in valid data for all columns in rows : ';
            this.errorRowsToDisplay = [];
            this.errorRowSet = new Set();
            this.allRowsToDisplay = [];
            this.disableSave = false;
        })
        .catch(err => {
            this.showToast('Error', err.body?.message || 'Insert failed', 'error');
        });
    }

    prepareInsertPayload() {
        debugger;
    const fyMap = new Map();

    this.allRowsToDisplay.forEach(row => {
        const fyName = row[1];
        const startD = this.formatToYYYYMMDD(row[2]);
        const endD   = this.formatToYYYYMMDD(row[3]);

        const startKey = startD;
        const endKey   = endD;
        const fyKey = `${startKey}|${endKey}`;

        if (!fyMap.has(fyKey)) {
            fyMap.set(fyKey, {
                fiscalYear: {
                    Name: fyName,
                    Start_Date__c: startD,
                    End_Date__c: endD
                },
                monthlyTargets: []
            });
        }

        fyMap.get(fyKey).monthlyTargets.push({
            username: row[4],          
            month: row[5],
            divisionCode: row[6],
            targetAmount: Number(row[7]),
            businessUnit: this.divCodesByBU[row[6]],
        });
    });

        return Array.from(fyMap.values());
    }
    showToast(title, message, variant) {
        this.dispatchEvent(
            new ShowToastEvent({
                title: title,
                message: message,
                variant: variant, 
                mode: 'dismissable'
            })
        );
    }
    jobPaginationCallback(event){
        debugger
        this.paginatedRowsToDisplay = event.detail.recordToDisplay || [];
        this.curPageNum = event.detail.curPage || 1;
        this.refreshItemsToDisplay();
    }
    refreshItemsToDisplay() {
        debugger;
        const page = this.curPageNum || 1;
        this.paginatedRowsToDisplay = this.canShowValidTable?[...this.allRowsToDisplay.slice((page - 1) * this.pageSize, page * this.pageSize)]:[...this.errorRowsToDisplay.slice((page - 1) * this.pageSize, page * this.pageSize)];
    }
    get recordsToDisplay(){
        return this.canShowValidTable?this.allRowsToDisplay:this.errorRowsToDisplay;
    }
    get showPaginationComp(){
        return this.allRowsToDisplay.length>0 || this.errorRowsToDisplay.length>0;
    }
}