import { LightningElement,track } from 'lwc';

export default class TodayTaskDateSlider extends LightningElement {
    @track visibleDates = [];
    @track selectedDate = new Date();
    @track range; // Number of dates on either side of selected
    centerIndex = 0; // Used for navigation

    connectedCallback() {
        window.addEventListener('resize', this.checkWidth);
        this.checkWidth();
    }
    disconnectedCallback() {
        window.removeEventListener('resize', this.checkWidth);
    }

    checkWidth = () => {
        debugger;
        if(window.innerWidth <= 576){
            this.range = 1;
            this.updateVisibleDates();
        }else{
            this.range = 3;
            this.updateVisibleDates();
        }
    }

    updateVisibleDates() {
        this.visibleDates = [];
    
        for (let i = -this.range; i <= this.range; i++) {
            const date = new Date(this.selectedDate);
            date.setDate(date.getDate() + i + this.centerIndex);
    
            const key = date.toDateString();
            const isSelected = key === new Date(this.selectedDate).toDateString();
    
            this.visibleDates.push({
                key,
                day: date.getDate(),
                month: date.toLocaleString('default', { month: 'short' }),
                className: isSelected ? 'date-button selected' : 'date-button',
                fullDate: new Date(date)
            });
        }
    
        this.formatSelectedDate(this.selectedDate);
    }
    

    handlePrevious() {
        this.selectedDate.setDate(this.selectedDate.getDate() - 1); // update selectedDate
        this.updateVisibleDates();
    }
    
    handleNext() {
        this.selectedDate.setDate(this.selectedDate.getDate() + 1); // update selectedDate
        this.updateVisibleDates();
    }
    

    handleDateSelect(event) {
        const key = event.currentTarget.dataset.key;
        const selected = this.visibleDates.find(d => d.key === key);
        if (selected) {
            this.selectedDate = new Date(selected.fullDate);
            this.updateVisibleDates();
        }
    }

    formatSelectedDate(date) {
        const today = new Date().toDateString();
        const labelParts = [
            date.toLocaleDateString('en-GB', {
                day: 'numeric',
                month: 'short',
                year: 'numeric'
            }),
            date.toLocaleDateString('en-GB', { weekday: 'long' })
        ];

        if (date.toDateString() === today) {
            labelParts.push('Today');
        }

        this.dispatchEvent (new CustomEvent('datechange', {
            detail: {
                message: labelParts
            }
        }));
    }
}