import { LightningElement, track, api } from 'lwc';

export default class TravelInsightsMonthbar extends LightningElement {
    @track selectedMonth;
    @track visibleMonths = [];
    _isDesktop;
    @api get isDesktop() {
        return this._isDesktop;
    }
    set isDesktop(value) {
        this._isDesktop = value;
        this.generateMonths(); 
        this.setInitialMonth();
        this.updateVisibleMonths();
        this.dispatchSelectedMonth();
    }
    allMonths = [];
    currentStartIndex = 0;
    connectedCallback() {
        this.generateMonths(); 
        this.setInitialMonth();
        this.updateVisibleMonths();
        this.dispatchSelectedMonth(); 
    }
    generateMonths(direction = 'both', count = 12) {
        if (!this.allMonths.length) {
            const now = new Date();
            const key = this.formatMonthKey(now);
            this.allMonths.push({
                key,
                label: this.getMonthLabel(now),
                subLabel: this.getSubLabel(now),
                date: new Date(now)
            });
        }
        const newMonths = [];
        if (direction === 'past' || direction === 'both') {
            const first = this.allMonths[0].date;
            const baseYear = first.getFullYear();
            const baseMonth = first.getMonth();
            for (let i = count; i >= 1; i--) {
                const date = new Date(baseYear, baseMonth - i);
                newMonths.push({
                    key: this.formatMonthKey(date),
                    label: this.getMonthLabel(date),
                    subLabel: this.getSubLabel(date),
                    date
                });
            }
        }
        if (direction === 'future' || direction === 'both') {
            const last = this.allMonths[this.allMonths.length - 1].date;
            const baseYear = last.getFullYear();
            const baseMonth = last.getMonth();
            for (let i = 1; i <= count; i++) {
                const date = new Date(baseYear, baseMonth + i);
                newMonths.push({
                    key: this.formatMonthKey(date),
                    label: this.getMonthLabel(date),
                    subLabel: this.getSubLabel(date),
                    date
                });
            }
        }
        this.allMonths = [
            ...newMonths.slice(0, count),
            ...this.allMonths,
            ...newMonths.slice(count)
        ];
    }
    formatMonthKey(date) {
        return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}`;
    }
    getMonthLabel(date) {
        const monthFormat = this.isDesktop ? 'long' : 'short';
        return date.toLocaleString('default', { month: monthFormat }) + `, ${date.getFullYear()}`;
    }
    getSubLabel(date) {
        const now = new Date();
        if (date.getFullYear() === now.getFullYear() && date.getMonth() === now.getMonth()) {
            return this._isDesktop ? '(Current Month)' : '(Current)';
        }
        if (this._isDesktop && date < now) return '(Past Beats)';
        return '';
    }
    setInitialMonth() {
        const visibleMonths = this._isDesktop ? 2 : 1;
        const now = new Date();
        this.selectedMonth = this.formatMonthKey(now);
        this.currentStartIndex = this.allMonths.findIndex(m => m.key === this.selectedMonth) - visibleMonths;
        if (this.currentStartIndex < 0) this.currentStartIndex = 0;
    }
    updateVisibleMonths() {
        const visibleCount = this.isDesktop ? 5 : 3;
        this.visibleMonths = this.allMonths.slice(this.currentStartIndex, this.currentStartIndex + visibleCount)
            .map(month => ({
                ...month,
                class: `month-tile ${month.key === this.selectedMonth ? 'selected' : ''}`,
                subClass: `sub-label ${month.key === this.selectedMonth ? 'selected' : ''}`
            }));
    }
    handleNext() {
        const visibleCount = this.isDesktop ? 5 : 3;
        let selectedIndex = this.allMonths.findIndex(m => m.key === this.selectedMonth);
        if (selectedIndex === -1) {
            selectedIndex = 0;
        }
        const nextIndex = selectedIndex + 1;
        if (nextIndex >= this.allMonths.length) {
            this.generateMonths('future', 12);
        }
        this.selectedMonth = this.allMonths[nextIndex]?.key;
        this.currentStartIndex = Math.max(0, nextIndex - Math.floor(visibleCount / 2));
        this.updateVisibleMonths();
        this.dispatchSelectedMonth();
    }
    handlePrevious() {
        const visibleCount = this.isDesktop ? 5 : 3;
        let selectedIndex = this.allMonths.findIndex(m => m.key === this.selectedMonth);
        if (selectedIndex === -1) {
            selectedIndex = 0;
        }
        const prevIndex = selectedIndex - 1;
        if (prevIndex < 0) {
            this.generateMonths('past', 12);
            this.currentStartIndex = 12; 
        } else {
            this.selectedMonth = this.allMonths[prevIndex]?.key;
            this.currentStartIndex = Math.max(0, prevIndex - Math.floor(visibleCount / 2));
        }
        this.updateVisibleMonths();
        this.dispatchSelectedMonth();
    }
    handleMonthClick(event) {
        const monthKey = event.currentTarget.dataset.id;
        this.selectedMonth = monthKey;
        this.updateVisibleMonths();
        this.dispatchSelectedMonth();
    }
    dispatchSelectedMonth() {
        this.dispatchEvent(new CustomEvent('selectedmonth', {
            detail: this.selectedMonth
        }));
    }
}