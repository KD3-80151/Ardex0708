import { LightningElement,api,track } from 'lwc';
import sendForVisitApproval from '@salesforce/apex/salesServiceVisitController.sendForVisitApproval';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';

export default class BeatPlanCalendar extends LightningElement {
    @track days = [];
    weekDays = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    _schedularCalendarData = {};
    @api visitList = [];
    @api selectedData = {};
    @api isApproved = false;
    @api newBeatPlan = false;
    _selectedMonth = '';
    @api
    set selectedMonth(value) {
        this._selectedMonth = value || '';
        this.generateCalendar();
    }
    get selectedMonth() {
        return this._selectedMonth;
    }
    @api
    set schedularCalendarData(value) {
        this._schedularCalendarData = value || {};
        this.generateCalendar(); 
    }
    get schedularCalendarData() {
        return this._schedularCalendarData;
    }
    get showIcon(){
        console.log('this.newBeatPlan ===> ' + this.newBeatPlan);
        console.log('this.isApproved ===> ' + this.isApproved);   
        const showCloseIcon = (this.newBeatPlan == false || this.isApproved == false) ? true : false;
        return showCloseIcon;
    }
    connectedCallback() {
        debugger;
        console.log('_schedularCalendarData in connectedCallback:', this._schedularCalendarData);
        this.generateCalendar();
    }
    generateCalendar() {
        let year, month;
        if (this._selectedMonth && typeof this._selectedMonth === 'string') {
            const [yearStr, monthStr] = this._selectedMonth.split('-');
            year = parseInt(yearStr, 10);
            month = parseInt(monthStr, 10);
        }
        if (isNaN(year) || isNaN(month)) {
            const today = new Date();
            year = today.getFullYear();
            month = today.getMonth() + 1;
        }
        const jsMonth = month - 1;
        const firstDayOfMonth = new Date(year, jsMonth, 1);
        const startDay = firstDayOfMonth.getDay();
        const daysInMonth = new Date(year, month, 0).getDate();
        const daysArray = [];
        for (let i = 0; i < startDay; i++) {
            daysArray.push({ key: `empty-${i}`, dayNumber: '', events: [] });
        }
        for (let date = 1; date <= daysInMonth; date++) {
            const key = `day-${year}-${month}-${date}`;
            const dateStr = `${year}-${month.toString().padStart(2, '0')}-${date.toString().padStart(2, '0')}`;
            const events = this.getEventsForDate(date);
            daysArray.push({ key, dayNumber: date, date: dateStr, events });
        }
        this.days = daysArray;
    }

    @track selectedVisitData = {};
    handleInputChange(event) {
        debugger;
        const { name, value } = event.target;
        this.selectedVisitData[name] = value;
    }
    getEventsForDate(date) {
        debugger;
        return this._schedularCalendarData?.[date] || [];
    }
    sendVisitIdToParent(event){
        debugger;
        const visitId = event.currentTarget.dataset.id || '';
        const customEvent = new CustomEvent('selectedvisit', {detail: visitId});
        this.dispatchEvent(customEvent);
    }
    @track selectedVisit = {};
    @track isShowModal = false;
    showModalBox(event) {
        debugger;
        const id = event.currentTarget.dataset.id || '';
        this.isShowModal = true;
        const visit = this.visitList.find(visit => visit.Id === id); 
        const allCalendarVisits = Object.values(this._schedularCalendarData || {}).flat();
        const schedularCalendarVisit = allCalendarVisits.find(visit => visit.id === id);
        if (visit) {
            const visitDateTime = new Date(visit.Visit_Date_Time__c);
            const visitDate = visitDateTime.toLocaleDateString(); 
            const visitTime = visitDateTime.toLocaleTimeString([], {hour: '2-digit',minute: '2-digit',hour12: true});
            this.selectedVisit = {...visit, Id: visit.Id,
                visitType: visit?.Visit_Type__c || '',taskId: '', route: visit?.Route__r?.Name || '',visitDate: visitDate, underApproval : schedularCalendarVisit?.underApproval || false, approvalStatus: schedularCalendarVisit?.approvalStatus || '',
                visitStatus: visit?.Visit_Status__c || '', description: visit?.Visit_Description__c || '', beatId: visit?.Name || '', showApprovalButton: schedularCalendarVisit?.showApprovalButton || false,
                beatMonth: visit?.Month__c || '', clientName: visit?.Account__r?.Name || visit?.Lead__r?.LastName || visit?.Project__r?.Name || visit?.Sample_Demo__r?.Name || visit?.Opportunity__r?.Name || visit?.Case__r?.CaseNumber || visit.Name,
                visitTime: visitTime, duration: visit?.Visit_Duration__c || ''
            };
        }
    }
    hideModalBox() {  
        this.isShowModal = false;
    }
    submitForApproval() {
        sendForVisitApproval({ visitId: this.selectedVisit.Id })
        .then(result => {
            this.isShowModal = false;
            this.showToast('Success', 'Visit submitted for approval successfully!!!', 'success');
        })
        .catch(error => {
            console.error('Error submitting visit for approval:', error);
            this.showToast('Error', 'Failed to submit visit for approval.', 'error');
        });
    }

    showToast(title, message, variant) {
        const event = new ShowToastEvent({
            title: title,
            message: message,
            variant: variant,
        });
        this.dispatchEvent(event);
    }
}